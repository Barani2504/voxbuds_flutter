import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';

/// Chats tab scaffold (full threads, Echoes, and Drop-to-Send land in Phase 3).
class ChatsPlaceholderScreen extends StatelessWidget {
  /// Creates a [ChatsPlaceholderScreen].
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
              Text('Chats', style: type.display),
              const SizedBox(height: 8),
              Text(
                'Private messages, shared song cards, and circle Echoes unlock in Phase 3.',
                style: type.body.copyWith(color: colors.muted),
              ),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => context.go('/library'),
                child: const Text('Browse library'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
