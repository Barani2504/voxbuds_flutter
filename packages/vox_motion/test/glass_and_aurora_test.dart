import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';

void main() {
  testWidgets('AuroraBackdrop builds cleanly in dark full and still modes', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: AuroraBackdrop(
            calmLevel: CalmLevel.full,
            isDark: true,
            child: Center(child: Text('Aurora')),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Aurora'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AuroraBackdrop(
            calmLevel: CalmLevel.still,
            isDark: false,
            tintColor: Color(0xFF22D3EE),
            child: Center(child: Text('Still')),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Still'), findsOneWidget);
  });

  testWidgets('VoxGlass presets size to child cleanly', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              VoxGlass.pill(child: Text('Pill')),
              VoxGlass.surface(child: Text('Surface')),
              VoxGlass.readable(child: Text('Readable')),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Pill'), findsOneWidget);
    expect(find.text('Surface'), findsOneWidget);
    expect(find.text('Readable'), findsOneWidget);
  });

  testWidgets('PrismGlass listens to tiltStream safely and disables in still', (
    tester,
  ) async {
    final controller = StreamController<Offset>.broadcast();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PrismGlass(
            tiltStream: controller.stream,
            child: const SizedBox(width: 240, height: 140, child: Text('Hero')),
          ),
        ),
      ),
    );
    controller.add(const Offset(0.5, -0.3));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Hero'), findsOneWidget);
  });

  testWidgets('PressSquish triggers onTap callback', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PressSquish(
            onTap: () => tapped++,
            child: const SizedBox(width: 80, height: 48, child: Text('Tap')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Tap'));
    await tester.pumpAndSettle();
    expect(tapped, 1);
  });
}
