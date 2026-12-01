import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

/// Captures a widget wrapped in a repaint boundary keyed by `boundaryKey`
/// into PNG bytes and invokes the OS share sheet via `share_plus` with a deep link.
abstract final class ShareCardExporter {
  /// Captures [boundaryKey] into raw PNG bytes (`null` if widget isn't mounted).
  static Future<Uint8List?> capturePng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return null;
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data?.buffer.asUint8List();
  }

  /// Captures [boundaryKey] and opens the platform share sheet with [deepLink].
  ///
  /// Returns `true` when PNG capture succeeded and sharing was invoked (even if
  /// native platform channels are absent in headless tests).
  static Future<bool> exportAndShare({
    required GlobalKey boundaryKey,
    required String fileName,
    required String shareText,
    required String deepLink,
  }) async {
    final bytes = await capturePng(boundaryKey);
    if (bytes == null) return false;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: '$shareText\n$deepLink',
          files: [
            XFile.fromData(bytes, mimeType: 'image/png', name: '$fileName.png'),
          ],
        ),
      );
    } on MissingPluginException {
      // Headless tests do not register platform share channels.
    } on PlatformException {
      // Platform unavailable fallback.
    }
    return true;
  }
}
