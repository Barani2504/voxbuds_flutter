import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Calm Switch levels controlling motion across the interface.
enum CalmLevel {
  /// Beat pulses, drift, and expressive liquid motion enabled.
  full,

  /// Functional state-explaining transitions kept; beat pulses and trails off.
  gentle,

  /// Simple crossfades only; spatial movement disabled.
  still,
}

/// Returns the stricter of [a] and [b].
CalmLevel stricterCalmLevel(CalmLevel a, CalmLevel b) {
  return a.index >= b.index ? a : b;
}

/// Reason why effective motion is stricter than the user's Calm Switch pick.
enum MotionConstraintReason {
  /// OS accessibility reduce-motion (`MediaQuery.disableAnimations`) is enabled.
  osReduceMotion,

  /// Device battery saver / low-power mode is active.
  lowPower,

  /// User enabled Focus Flow.
  focusFlow,

  /// Auto-downgraded from Full to Gentle after sustained frame jank.
  frameBudget,
}

/// Canonical Vox Motion duration tokens.
abstract final class VoxMotionDurations {
  /// Press feedback and ticks (120ms).
  static const Duration micro = Duration(milliseconds: 120);

  /// Menus, bubbles, and standard state changes (240ms).
  static const Duration standard = Duration(milliseconds: 240);

  /// Drops and portals (420ms).
  static const Duration expressive = Duration(milliseconds: 420);

  /// Mood-Morph transition duration (600ms).
  static const Duration moodMorph = Duration(milliseconds: 600);

  /// Once-per-flow hero moments (640ms).
  static const Duration hero = Duration(milliseconds: 640);
}

/// Canonical Vox Motion easing curves.
abstract final class VoxMotionCurves {
  /// Strong ease-out for entering or settling elements.
  static const Curve easeOut = Cubic(0.23, 1, 0.32, 1);

  /// Smooth in-out curve for screen-spanning arcs and portals.
  static const Curve easeInOut = Cubic(0.65, 0, 0.35, 1);
}

/// Spring presets matching the React Vox Motion specification.
abstract final class VoxMotionSprings {
  /// Snappy spring for toggles, Orb snap, and quick settles.
  static const SpringDescription snappy = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 32,
  );

  /// Soft spring for portals and sheets.
  static const SpringDescription soft = SpringDescription(
    mass: 1,
    stiffness: 220,
    damping: 26,
  );

  /// Heavy spring for Aux hand-offs and weighty elements.
  static const SpringDescription heavy = SpringDescription(
    mass: 1,
    stiffness: 140,
    damping: 22,
  );
}

/// Functional Mood Compass coordinate (`x`: calm -> energetic, `y`: dark -> bright).
@immutable
class MoodPoint {
  /// Creates a normalized mood coordinate clamped to `0..1`.
  const new({required this.x, required this.y});

  /// Linearly interpolates between two [MoodPoint] values.
  factory lerp(MoodPoint a, MoodPoint b, double t) {
    return MoodPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t);
  }

  /// Default balanced mood coordinate.
  static const MoodPoint neutral = MoodPoint(x: 0.5, y: 0.5);

  /// Calm-to-energetic axis (`0.0` calm, `1.0` energetic).
  final double x;

  /// Dark-to-bright axis (`0.0` dark, `1.0` bright).
  final double y;

  /// Tempo multiplier derived from energy (`1.2` calm down to `0.8` energetic).
  double get tempoMultiplier => 1.2 - x.clamp(0.0, 1.0) * 0.4;

  /// Human-readable mood label matching the prototype 3x3 compass grid.
  String get label {
    const grid = <List<String>>[
      <String>['Brooding', 'Dark pulse', 'Intense'],
      <String>['Mellow', 'Steady', 'Driving'],
      <String>['Dreamy', 'Sunny', 'Euphoric'],
    ];
    final col = (x.clamp(0.0, 0.999) * 3).floor();
    final row = (y.clamp(0.0, 0.999) * 3).floor();
    return grid[row][col];
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoodPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// Functional mood ramp built from the Midnight Violet Glass palette:
/// Cyan (`#22D3EE`) calm -> Violet (`#7C3AED`) mid -> Magenta (`#EC4899`) energetic,
/// with [MoodPoint.y] shifting lightness.
Color moodRampColor(MoodPoint mood) {
  const calmCyan = Color(0xFF22D3EE);
  const midViolet = Color(0xFF7C3AED);
  const hotMagenta = Color(0xFFEC4899);

  final x = mood.x.clamp(0.0, 1.0);
  final y = mood.y.clamp(0.0, 1.0);

  final base = x <= 0.5
      ? Color.lerp(calmCyan, midViolet, x * 2)!
      : Color.lerp(midViolet, hotMagenta, (x - 0.5) * 2)!;

  final hsl = HSLColor.fromColor(base);
  final lightnessShift = (y - 0.5) * 0.18;
  return hsl
      .withLightness((hsl.lightness + lightnessShift).clamp(0.36, 0.72))
      .toColor();
}

/// Beat position (`count` whole beats, `phase` `0..1` inside the current beat).
class BeatPosition {
  /// Creates a beat position snapshot.
  const new({required this.count, required this.phase});

  /// Whole beats elapsed.
  final int count;

  /// Fractional progress within the current beat (`0..1`).
  final double phase;
}

/// Pure BeatClock math shared across all beat-synchronized widgets.
abstract final class BeatMath {
  /// Maximum beat pulse frequency in Hz (strictly <= 2.5 Hz).
  static const double maxPulseHz = 2.5;

  /// Maximum allowed scale amplification on Orb and artwork (2%).
  static const double maxScaleBoost = 0.02;

  /// Maximum allowed ring thickness amplification (6%).
  static const double maxRingThicknessBoost = 0.06;

  /// Computes normalized song energy (`0.1..1.0`) from [bpm] and deterministic [seed].
  static double songEnergy(int bpm, {int seed = 0}) {
    final base = (bpm - 70) / 100.0;
    final wobble = (seed.abs() % 5) * 0.03;
    return (base + wobble).clamp(0.1, 1.0);
  }

  /// Rate-limits fast tempos so pulses stay at or below 2.5 Hz (150 BPM).
  static int safeBeatDivisor(int bpm) {
    if (bpm <= 0) return 1;
    return (bpm / 60.0) > maxPulseHz ? 2 : 1;
  }

  /// Computes beat count and phase for [bpm] at [elapsed].
  static BeatPosition beatAt(int bpm, Duration elapsed) {
    if (bpm <= 0) {
      return const BeatPosition(count: 0, phase: 0);
    }
    final t = (elapsed.inMicroseconds / 1000000.0) * (bpm / 60.0);
    final count = t.floor();
    return BeatPosition(count: count, phase: t - count);
  }

  /// Kick-envelope pulse shape: instant attack, cubic decay.
  static double pulse(double phase) {
    final p = phase.clamp(0.0, 1.0);
    return math.pow(1.0 - p, 3).toDouble();
  }
}

/// `ThemeExtension` carrying Listening Room motion radii and active calm tier.
@immutable
class VoxMotionTheme extends ThemeExtension<VoxMotionTheme> {
  /// Creates a [VoxMotionTheme].
  const new({
    required this.calmLevel,
    required this.tempoMultiplier,
    this.mood = MoodPoint.neutral,
    this.chipRadius = 8,
    this.coverRadius = 6,
    this.listRowRadius = 0,
    this.chatBubbleRadius = 18,
    this.chatBubbleTailRadius = 4,
    this.sheetRadius = 28,
  });

  /// Effective motion tier.
  final CalmLevel calmLevel;

  /// Duration multiplier from the current Mood Compass position.
  final double tempoMultiplier;

  /// Active functional Mood Compass coordinate.
  final MoodPoint mood;

  /// Radius for chips (`8`).
  final double chipRadius;

  /// Radius for cover art (`6`).
  final double coverRadius;

  /// Radius for full-bleed list rows (`0`).
  final double listRowRadius;

  /// Primary radius for chat bubbles (`18`).
  final double chatBubbleRadius;

  /// Tail corner radius for chat bubbles (`4`).
  final double chatBubbleTailRadius;

  /// Radius for modal sheets (`28`).
  final double sheetRadius;

  /// Scales [base] duration by [calmLevel] and [tempoMultiplier].
  Duration scaledDuration(Duration base) {
    if (calmLevel == CalmLevel.still) {
      return base < const Duration(milliseconds: 200)
          ? base
          : const Duration(milliseconds: 200);
    }
    return Duration(
      milliseconds: (base.inMilliseconds * tempoMultiplier).round(),
    );
  }

  @override
  VoxMotionTheme copyWith({
    CalmLevel? calmLevel,
    double? tempoMultiplier,
    MoodPoint? mood,
    double? chipRadius,
    double? coverRadius,
    double? listRowRadius,
    double? chatBubbleRadius,
    double? chatBubbleTailRadius,
    double? sheetRadius,
  }) {
    return VoxMotionTheme(
      calmLevel: calmLevel ?? this.calmLevel,
      tempoMultiplier: tempoMultiplier ?? this.tempoMultiplier,
      mood: mood ?? this.mood,
      chipRadius: chipRadius ?? this.chipRadius,
      coverRadius: coverRadius ?? this.coverRadius,
      listRowRadius: listRowRadius ?? this.listRowRadius,
      chatBubbleRadius: chatBubbleRadius ?? this.chatBubbleRadius,
      chatBubbleTailRadius: chatBubbleTailRadius ?? this.chatBubbleTailRadius,
      sheetRadius: sheetRadius ?? this.sheetRadius,
    );
  }

  @override
  VoxMotionTheme lerp(ThemeExtension<VoxMotionTheme>? other, double t) {
    if (other is! VoxMotionTheme) return this;
    return VoxMotionTheme(
      calmLevel: t < 0.5 ? calmLevel : other.calmLevel,
      tempoMultiplier:
          tempoMultiplier + (other.tempoMultiplier - tempoMultiplier) * t,
      mood: MoodPoint.lerp(mood, other.mood, t),
      chipRadius: chipRadius + (other.chipRadius - chipRadius) * t,
      coverRadius: coverRadius + (other.coverRadius - coverRadius) * t,
      listRowRadius: listRowRadius + (other.listRowRadius - listRowRadius) * t,
      chatBubbleRadius:
          chatBubbleRadius + (other.chatBubbleRadius - chatBubbleRadius) * t,
      chatBubbleTailRadius:
          chatBubbleTailRadius +
          (other.chatBubbleTailRadius - chatBubbleTailRadius) * t,
      sheetRadius: sheetRadius + (other.sheetRadius - sheetRadius) * t,
    );
  }
}
