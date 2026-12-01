import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// Calm Switch: the single control for how much the interface moves (`Full` / `Gentle` / `Still`).
///
/// Displays the active constraint reason if OS reduce-motion, `battery_plus` Low Power,
/// Focus Flow, or `FrameBudgetMonitor` holds motion stricter than the user's pick.
class CalmSwitch extends ConsumerWidget {
  /// Creates a [CalmSwitch].
  const new({super.key, this.compact = false, this.onLevelChanged});

  /// Hides the descriptive helper line below the selector when `true`.
  final bool compact;

  /// Optional callback invoked after the user selects a new [CalmLevel].
  final ValueChanged<CalmLevel>? onLevelChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = ref.watch(motionLevelProvider);
    final notifier = ref.read(motionLevelProvider.notifier);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          label: 'Motion level selector',
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              children: CalmLevel.values.map((level) {
                final selected = motion.userCalm == level;
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: selected,
                    label: '${_label(level)} motion',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        notifier.setUserCalm(level);
                        onLevelChanged?.call(level);
                      },
                      child: AnimatedContainer(
                        duration: motion.isStill
                            ? Duration.zero
                            : VoxMotionDurations.micro,
                        curve: VoxMotionCurves.easeOut,
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: selected
                              ? colors.onSurface
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _LevelGlyph(
                              level: level,
                              color: selected
                                  ? colors.surface
                                  : colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                _label(level),
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: selected
                                      ? colors.surface
                                      : colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 8),
          Text(
            _hint(motion.userCalm),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
        if (motion.constraintReason != null &&
            motion.effectiveLevel != motion.userCalm) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Running at ${_label(motion.effectiveLevel)}: ${_reasonText(motion.constraintReason!)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (motion.constraintReason ==
                    MotionConstraintReason.frameBudget)
                  TextButton(
                    onPressed: notifier.reEnableFullMotion,
                    child: const Text('Re-enable Full'),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  static String _label(CalmLevel level) => switch (level) {
    CalmLevel.full => 'Full',
    CalmLevel.gentle => 'Gentle',
    CalmLevel.still => 'Still',
  };

  static String _hint(CalmLevel level) => switch (level) {
    CalmLevel.full =>
      'Beat pulses on the Orb, artwork, and live presence drift stay on.',
    CalmLevel.gentle =>
      'Transitions that explain what changed stay on. Ambient pulses stop.',
    CalmLevel.still =>
      'Every transition is a simple fade. Nothing moves across the screen.',
  };

  static String _reasonText(MotionConstraintReason reason) => switch (reason) {
    MotionConstraintReason.osReduceMotion =>
      'your device asks apps to reduce motion.',
    MotionConstraintReason.lowPower => 'Low Power Mode is on.',
    MotionConstraintReason.focusFlow => 'Focus Flow is on.',
    MotionConstraintReason.frameBudget =>
      'dropped from Full to keep frames smooth.',
  };
}

class _LevelGlyph extends StatelessWidget {
  const new({required this.level, required this.color});

  final CalmLevel level;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final heights = switch (level) {
      CalmLevel.full => const [6.0, 12.0, 9.0],
      CalmLevel.gentle => const [6.0, 8.0, 7.0],
      CalmLevel.still => const [6.0, 6.0, 6.0],
    };

    return ExcludeSemantics(
      child: SizedBox(
        height: 12,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < heights.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Container(
                width: 2.5,
                height: heights[i],
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
