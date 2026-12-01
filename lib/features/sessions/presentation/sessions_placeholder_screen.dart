import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';

/// LIVE Sessions tab scaffold (full RTDB Pass the Aux & Sync Room arrives in Phase 4).
class SessionsPlaceholderScreen extends StatelessWidget {
  /// Creates a [SessionsPlaceholderScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.sodium,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Live',
                  style: type.caption.copyWith(
                    color: colors.onSodium,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Listen live and in sync', style: type.display),
              const SizedBox(height: 8),
              Text(
                'Pass the Aux and Sync Room sessions connect here in Phase 4. While preparing a room, open the player to queue tracks and pin Echoes.',
                style: type.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => context.push('/now-playing'),
                child: const Text('Open player'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
