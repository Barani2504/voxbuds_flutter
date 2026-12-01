import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';

/// LIVE Sessions tab scaffold (full RTDB Pass the Aux & Sync Room arrives in Phase 4).
class SessionsPlaceholderScreen extends StatelessWidget {
  /// Creates a [SessionsPlaceholderScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: VoxGlass.readable(
            glowColor: VoxPalette.magenta,
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: VoxPalette.cyan.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: VoxPalette.cyan.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: VoxPalette.cyan,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Live',
                        style: type.caption.copyWith(
                          color: colors.cyan,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text('Listen live and in sync', style: type.display),
                const SizedBox(height: 8),
                Text(
                  'Pass the Aux and Sync Room sessions connect here in Phase 4. While preparing a room, open playback to queue tracks and pin Echoes.',
                  style: type.body.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 20),
                VoxAuroraButton(
                  label: 'Now playing',
                  onPressed: () => context.push('/now-playing'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
