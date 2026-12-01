import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

void main() {
  void expectTextAA(Color fg, Color bg, String label) {
    final ratio = VoxContrast.ratio(fg, bg);
    expect(
      ratio,
      greaterThanOrEqualTo(4.5),
      reason:
          '$label contrast ${ratio.toStringAsFixed(2)}:1 is below WCAG AA 4.5:1',
    );
  }

  void expectUiAA(Color fg, Color bg, String label) {
    final ratio = VoxContrast.ratio(fg, bg);
    expect(
      ratio,
      greaterThanOrEqualTo(3.0),
      reason:
          '$label UI contrast ${ratio.toStringAsFixed(2)}:1 is below WCAG AA 3.0:1',
    );
  }

  test('Day Listening Room text/background pairs meet WCAG AA (4.5:1)', () {
    final day = VoxColors.day();
    final surfaces = <String, Color>{
      'day.bg': day.bg,
      'day.surface': day.surface,
      'day.raised': day.raised,
    };

    for (final entry in surfaces.entries) {
      expectTextAA(day.text, entry.value, 'day.text on ${entry.key}');
      expectTextAA(day.muted, entry.value, 'day.muted on ${entry.key}');
      expectTextAA(day.brand, entry.value, 'day.brand on ${entry.key}');
      expectTextAA(day.link, entry.value, 'day.link on ${entry.key}');
      expectTextAA(day.error, entry.value, 'day.error on ${entry.key}');
      expectTextAA(day.success, entry.value, 'day.success on ${entry.key}');
      expectUiAA(day.uiBorder, entry.value, 'day.uiBorder on ${entry.key}');
    }

    expectTextAA(day.onBrand, day.brand, 'day.onBrand on day.brand');
    expectTextAA(day.onSodium, day.sodium, 'day.onSodium on day.sodium');
    expectUiAA(day.brand, day.bg, 'day.brand UI on day.bg');
    expectUiAA(day.sodium, day.text, 'day.sodium badge against Ink border');
  });

  test('Night Listening Room text/background pairs meet WCAG AA (4.5:1)', () {
    final night = VoxColors.night();
    final surfaces = <String, Color>{
      'night.bg': night.bg,
      'night.surface': night.surface,
      'night.raised': night.raised,
    };

    for (final entry in surfaces.entries) {
      expectTextAA(night.text, entry.value, 'night.text on ${entry.key}');
      expectTextAA(night.muted, entry.value, 'night.muted on ${entry.key}');
      expectTextAA(night.link, entry.value, 'night.link on ${entry.key}');
      expectTextAA(night.error, entry.value, 'night.error on ${entry.key}');
      expectTextAA(night.success, entry.value, 'night.success on ${entry.key}');
      expectUiAA(night.uiBorder, entry.value, 'night.uiBorder on ${entry.key}');
    }

    expectTextAA(night.onBrand, night.brand, 'night.onBrand on night.brand');
    expectTextAA(
      night.onSodium,
      night.sodium,
      'night.onSodium on night.sodium',
    );
    expectUiAA(night.brand, night.bg, 'night.brand UI on night.bg');
    expectUiAA(night.brand, night.surface, 'night.brand UI on night.surface');
  });

  test('Every Crew color selects a label color meeting WCAG AA (4.5:1)', () {
    for (final crew in CrewIdentity.values) {
      expectTextAA(
        crew.contrastLabel,
        crew.color,
        'Crew ${crew.label} (${crew.letterCode}) label on crew color',
      );
    }
  });
}
