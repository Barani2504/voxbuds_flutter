import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_type.dart';

void main() {
  test(
    'CrewIdentity assigns deterministic gradient pair and glyph per userId',
    () {
      final a = CrewIdentity.forUserId('user_maya');
      final b = CrewIdentity.forUserId('user_maya');
      expect(a, equals(b));
      expect(CrewIdentity.values.map((c) => c.glyph).toSet().length, 6);
      expect(CrewIdentity.values.map((c) => c.letterCode).toSet().length, 6);
    },
  );

  test('VoxColors.lerp interpolates Day to Night smoothly', () {
    final day = VoxColors.day();
    final night = VoxColors.night();
    final mid = day.lerp(night, 0.5);
    expect(mid.bg, isNot(day.bg));
    expect(mid.bg, isNot(night.bg));
    expect(day.lerp(night, 0).bg, day.bg);
    expect(day.lerp(night, 1).bg, night.bg);
  });

  test(
    'VoxType configures BricolageGrotesque and InstrumentSans with variations',
    () {
      final type = VoxType.fromColors(
        textColor: VoxPalette.dayInk,
        mutedColor: VoxPalette.dayMuted,
      );
      expect(type.display.fontFamily, VoxType.displayFamily);
      expect(type.body.fontFamily, VoxType.bodyFamily);

      final calmLyric = type.kineticLyric(
        energy: 0.1,
        color: VoxPalette.dayInk,
      );
      final chorusLyric = type.kineticLyric(
        energy: 0.95,
        color: VoxPalette.dayInk,
        activeWordBoost: true,
      );
      expect(calmLyric.fontFamily, VoxType.displayFamily);
      expect(calmLyric.fontVariations, isNotNull);
      expect(chorusLyric.fontVariations, isNotNull);
      expect(
        chorusLyric.fontVariations!.first.value,
        greaterThan(calmLyric.fontVariations!.first.value),
      );
    },
  );

  test('VoxTheme disables drop shadows and defines role radii', () {
    final dayTheme = VoxTheme.day(calmLevel: CalmLevel.gentle);
    final nightTheme = VoxTheme.night(calmLevel: CalmLevel.still);

    expect(dayTheme.shadowColor, Colors.transparent);
    expect(nightTheme.shadowColor, Colors.transparent);
    expect(dayTheme.cardTheme.elevation, 0);
    expect(nightTheme.appBarTheme.elevation, 0);
    expect(VoxRadii.pill, 999);
    expect(VoxRadii.chip, 999);
    expect(VoxRadii.card, 26);
    expect(VoxRadii.coverArt, 16);
    expect(VoxRadii.listRow, 18);
    expect(VoxRadii.chatBubble, 20);
    expect(VoxRadii.chatBubbleTail, 6);
    expect(VoxRadii.sheet, 28);
  });

  testWidgets(
    'SonicFingerprintArt renders deterministic CustomPaint with Semantics',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: VoxTheme.night(),
          home: const Scaffold(
            body: Center(child: SonicFingerprintArt(seedId: 's1', size: 72)),
          ),
        ),
      );

      expect(find.byType(SonicFingerprintArt), findsOneWidget);
      expect(find.bySemanticsLabel('Cover artwork for s1'), findsOneWidget);
    },
  );
}
