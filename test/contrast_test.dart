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

  test('Midnight Violet Glass Dark tokens meet WCAG AA on surfaces & worst-case glass scrim', () {
    final night = VoxColors.night();
    final worstCaseOrb = VoxContrast.alphaOver(
      VoxPalette.cyan.withValues(alpha: 0.25),
      VoxContrast.alphaOver(
        VoxPalette.violet.withValues(alpha: 0.35),
        night.bg,
      ),
    );
    final worstCaseVioletBlendedCover = Color.lerp(
      Colors.white,
      VoxPalette.violet,
      0.60,
    )!;

    final darkGlassOverOrb = VoxContrast.effectiveGlassBackdrop(
      worstCaseBehind: worstCaseOrb,
      bg: night.bg,
      scrimOpacity: 0.58,
      glassFill: night.glassFill,
    );
    final darkGlassOverBlendedLightCover = VoxContrast.effectiveGlassBackdrop(
      worstCaseBehind: worstCaseVioletBlendedCover,
      bg: night.bg,
      scrimOpacity: 0.78,
      glassFill: night.glassFill,
    );

    final surfaces = <String, Color>{
      'night.bg': night.bg,
      'night.surface': night.surface,
      'night.raised': night.raised,
      'darkGlassOverOrb': darkGlassOverOrb,
      'darkGlassOverBlendedLightCover': darkGlassOverBlendedLightCover,
    };

    for (final entry in surfaces.entries) {
      expectTextAA(night.ink, entry.value, 'night.ink on ${entry.key}');
      expectTextAA(night.muted, entry.value, 'night.muted on ${entry.key}');
      expectTextAA(night.link, entry.value, 'night.link on ${entry.key}');
      expectTextAA(night.cyan, entry.value, 'night.cyan on ${entry.key}');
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
    for (final stop in VoxPalette.auroraButtonStops) {
      expectTextAA(
        Colors.white,
        stop,
        'white CTA label on aurora button stop $stop',
      );
    }
  });

  test('Lavender Mist Light tokens meet WCAG AA on surfaces & worst-case glass scrim', () {
    final day = VoxColors.day();
    final worstCaseOrb = VoxContrast.alphaOver(
      VoxPalette.violet.withValues(alpha: 0.16),
      day.bg,
    );
    final darkCoverThroughScrim = VoxContrast.effectiveGlassBackdrop(
      worstCaseBehind: Colors.black,
      bg: day.bg,
      scrimOpacity: 0.78,
      glassFill: day.glassFill,
    );

    final surfaces = <String, Color>{
      'day.bg': day.bg,
      'day.surface': day.surface,
      'day.raised': day.raised,
      'lightGlassOverOrb': VoxContrast.effectiveGlassBackdrop(
        worstCaseBehind: worstCaseOrb,
        bg: day.bg,
        scrimOpacity: 0.60,
        glassFill: day.glassFill,
      ),
      'lightGlassOverDarkCover': darkCoverThroughScrim,
    };

    for (final entry in surfaces.entries) {
      expectTextAA(day.ink, entry.value, 'day.ink on ${entry.key}');
      expectTextAA(day.muted, entry.value, 'day.muted on ${entry.key}');
      expectTextAA(day.brand, entry.value, 'day.brand on ${entry.key}');
      expectTextAA(day.link, entry.value, 'day.link on ${entry.key}');
      expectTextAA(day.cyan, entry.value, 'day.cyan on ${entry.key}');
      expectTextAA(day.magenta, entry.value, 'day.magenta on ${entry.key}');
      expectTextAA(day.error, entry.value, 'day.error on ${entry.key}');
      expectTextAA(day.success, entry.value, 'day.success on ${entry.key}');
      expectUiAA(day.uiBorder, entry.value, 'day.uiBorder on ${entry.key}');
    }

    expectTextAA(day.onBrand, day.brand, 'day.onBrand on day.brand');
    expectTextAA(day.onSodium, day.sodium, 'day.onSodium on day.sodium');
  });

  test('Every Crew gradient pair selects an AA contrast label', () {
    for (final crew in CrewIdentity.values) {
      expectTextAA(
        crew.contrastLabel,
        crew.color,
        'Crew ${crew.label} (${crew.letterCode}) label on crew color',
      );
    }
  });
}
