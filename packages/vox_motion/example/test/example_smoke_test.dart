import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vox_motion_example/main.dart';

void main() {
  testWidgets('VoxMotionExampleApp renders and switches demo tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: VoxMotionExampleApp()));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Mood & Portal'), findsOneWidget);
    expect(find.text('Midnight Frequencies'), findsOneWidget);

    await tester.tap(find.text('Drop to Send'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Send song'), findsOneWidget);

    await tester.ensureVisible(find.text('Presence Drift'));
    await tester.tap(find.text('Presence Drift'));
    await tester.pump(const Duration(milliseconds: 50));

    await tester.ensureVisible(find.text('Calm & Budget'));
    await tester.tap(find.text('Calm & Budget'));
    await tester.pump(const Duration(milliseconds: 50));
  });
}
