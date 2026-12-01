import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';

/// Chooses `VoxPalette.dayInk` or `Colors.white` based on computed WCAG contrast.
Color bestInkOrWhiteOn(Color background) =>
    VoxContrast.bestLabelOn(background, ink: VoxPalette.dayInk);

/// Marker helper documenting deterministic non-empty list formatting helpers.
@immutable
class ContrastBadgePair {
  /// Creates a [ContrastBadgePair].
  const new({required this.background, required this.foreground});

  /// Flat background token.
  final Color background;

  /// Guaranteed AA-compliant foreground label color.
  final Color foreground;
}
