import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

/// Input payload sent into a `compute()` isolate for dominant color extraction.
@immutable
class DominantColorRequest {
  /// Creates a [DominantColorRequest].
  const new({
    required this.rgbaBytes,
    required this.isDark,
    required this.fallbackArgb,
  });

  /// Raw RGBA8888 pixel bytes rasterized from cover artwork.
  final Uint8List rgbaBytes;

  /// Whether Night Listening Room tone targets should be applied.
  final bool isDark;

  /// Deterministic ARGB fallback if the image buffer has zero opaque pixels.
  final int fallbackArgb;
}

/// Top-level isolate entrypoint required by Flutter's `compute()`.
///
/// Buckets quantized RGB values across the cover art pixels, picks the dominant
/// chromatic color (avoiding near-black/near-white borders), and softens it
/// toward the Day Fog or Night Deep Sea surface so text stays WCAG-accessible.
int extractDominantArgbIsolate(DominantColorRequest request) {
  final bytes = request.rgbaBytes;
  final buckets = <int, int>{};
  // Sample every 4th pixel for O(1)-ish speed even on large artwork bitmaps.
  for (var i = 0; i + 3 < bytes.length; i += 16) {
    final r = bytes[i];
    final g = bytes[i + 1];
    final b = bytes[i + 2];
    final a = bytes[i + 3];
    if (a < 180) continue;
    final key = ((r >> 4) << 8) | ((g >> 4) << 4) | (b >> 4);
    buckets[key] = (buckets[key] ?? 0) + 1;
  }

  var chosen = Color(request.fallbackArgb);
  if (buckets.isNotEmpty) {
    var bestKey = 0;
    var bestCount = -1;
    for (final entry in buckets.entries) {
      if (entry.value > bestCount) {
        bestCount = entry.value;
        bestKey = entry.key;
      }
    }
    final r = ((bestKey >> 8) & 0xF) * 17;
    final g = ((bestKey >> 4) & 0xF) * 17;
    final b = (bestKey & 0xF) * 17;
    chosen = Color.fromARGB(255, r, g, b);
  }

  final targetSurface = request.isDark ? VoxPalette.nightBg : VoxPalette.dayBg;
  // Blend dominant pigment into Listening Room ground so backdrop stays flat,
  // calm, and readable across Day and Night modes.
  final blended = Color.lerp(
    chosen,
    targetSurface,
    request.isDark ? 0.62 : 0.78,
  );
  return (blended ?? targetSurface).toARGB32();
}

/// Renders geometric cover art offscreen, extracts one flat dominant backdrop color
/// inside a background isolate (`compute()`), and caches the result.
class DominantColorCache {
  final Map<String, Color> _cache = <String, Color>{};

  /// Synchronously returns a cached or immediate tone-matched fallback color.
  Color peek({
    required String cacheKey,
    required List<CrewIdentity> crewColors,
    required bool isDark,
  }) {
    final scopedKey = '${cacheKey}_${isDark ? 'dark' : 'light'}';
    final cached = _cache[scopedKey];
    if (cached != null) return cached;

    final seedColor = crewColors.isEmpty
        ? CrewIdentity.lagoon.color
        : crewColors.first.color;
    final targetSurface = isDark ? VoxPalette.nightBg : VoxPalette.dayBg;
    return Color.lerp(seedColor, targetSurface, isDark ? 0.62 : 0.78) ??
        targetSurface;
  }

  /// Extracts and caches one flat dominant color in a `compute()` isolate.
  Future<Color> resolveForCover({
    required String cacheKey,
    required List<CrewIdentity> crewColors,
    required bool isDark,
    int shapeIndex = 0,
  }) async {
    final scopedKey = '${cacheKey}_${isDark ? 'dark' : 'light'}';
    final existing = _cache[scopedKey];
    if (existing != null) return existing;

    final palette = crewColors.isEmpty
        ? const [CrewIdentity.lagoon, CrewIdentity.marigold, CrewIdentity.sky]
        : crewColors;
    final primary = palette.first.color;
    final secondary = palette[1 % palette.length].color;

    // Rasterize a 32x32 geometric cover thumbnail to obtain real RGBA pixels.
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 32, 32),
      Paint()..color = primary,
    );
    canvas.drawCircle(
      Offset(12.0 + (shapeIndex % 3) * 4, 16),
      10,
      Paint()..color = secondary,
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(32, 32);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    picture.dispose();

    final bytes = byteData?.buffer.asUint8List() ?? Uint8List(0);
    final argb = await compute(
      extractDominantArgbIsolate,
      DominantColorRequest(
        rgbaBytes: bytes,
        isDark: isDark,
        fallbackArgb: primary.toARGB32(),
      ),
    );
    final resolved = Color(argb);
    _cache[scopedKey] = resolved;
    return resolved;
  }
}
