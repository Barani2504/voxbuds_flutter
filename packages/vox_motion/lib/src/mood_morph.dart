import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// User-triggered Mood-Morph container that smoothly animates the active mood
/// accent color (derived from [moodRampColor]) over 600ms (`Still` switches immediately).
class MoodMorphScope extends ConsumerWidget {
  /// Creates a [MoodMorphScope].
  const new({required this.builder, super.key});

  /// Builder receiving the interpolated mood color and label.
  final Widget Function(BuildContext context, Color moodColor, MoodPoint mood)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = ref.watch(motionLevelProvider);
    final targetColor = moodRampColor(motion.mood);

    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: targetColor),
      duration: motion.isStill ? Duration.zero : VoxMotionDurations.moodMorph,
      curve: VoxMotionCurves.easeOut,
      builder: (context, animatedColor, _) {
        return builder(context, animatedColor ?? targetColor, motion.mood);
      },
    );
  }
}
