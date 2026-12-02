import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

bool _fontsLoaded = false;

/// Loads bundled Google Fonts and Material Icons into the headless test runner
/// so screenshot captures reflect real typography instead of Ahem blocks.
Future<void> loadVoxTestFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;

  await _loadFont(
    'BricolageGrotesque',
    'assets/fonts/BricolageGrotesque-Variable.ttf',
  );
  await _loadFont('InstrumentSans', 'assets/fonts/InstrumentSans-Variable.ttf');

  final iconsFile = File(
    r'C:\dev\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.syncValue(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Future<void> _loadFont(String family, String relativePath) async {
  final file = File(relativePath);
  if (!file.existsSync()) return;
  final bytes = await file.readAsBytes();
  final loader = FontLoader(family)
    ..addFont(Future.syncValue(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// Renders [child] at 390x844 logical pixels inside a RepaintBoundary and
/// writes a PNG to [outputPath].
Future<void> captureWidgetScreenshot(
  WidgetTester tester, {
  required Widget child,
  required String outputPath,
  Duration settleDuration = const Duration(milliseconds: 550),
  double pixelRatio = 2.0,
}) async {
  await tester.runAsync(loadVoxTestFonts);
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = Size(390 * pixelRatio, 844 * pixelRatio);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  final boundaryKey = GlobalKey();
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: ProviderScope(child: child),
    ),
  );
  // Advance frames deterministically so infinite ambient/pulse tickers don't hang.
  for (var i = 0; i < 6; i++) {
    await tester.pump(
      Duration(milliseconds: settleDuration.inMilliseconds ~/ 6),
    );
  }

  final bytes = await tester.runAsync(() async {
    final renderObject =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });

  final outFile = File(outputPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsBytesSync(bytes!);
}
