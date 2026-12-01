import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Recoverable system state kind displayed by [SystemStatesScreen].
enum VoxSystemStateKind {
  offline('Offline'),
  error('Error'),
  emptyLibrary('Empty library'),
  noResults('No results'),
  loading('Loading');

  new(this.label);

  final String label;
}

/// System states showcase & reusable error/empty/offline recovery cards.
class SystemStatesScreen extends ConsumerStatefulWidget {
  /// Creates a [SystemStatesScreen].
  const new({super.key, this.initialState = VoxSystemStateKind.offline});

  /// Selected state to preview on open.
  final VoxSystemStateKind initialState;

  @override
  ConsumerState<SystemStatesScreen> createState() => _SystemStatesScreenState();
}

class _SystemStatesScreenState extends ConsumerState<SystemStatesScreen> {
  late VoxSystemStateKind _kind;

  @override
  void initState() {
    super.initState();
    _kind = widget.initialState;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left),
        ),
        title: Text('System states', style: type.title),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                for (final item in VoxSystemStateKind.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      label: Text(item.label),
                      selected: _kind == item,
                      onSelected: (_) => setState(() => _kind = item),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.line),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: switch (_kind) {
                  VoxSystemStateKind.loading => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 16),
                      Text('Loading Listening Room', style: type.title),
                      const SizedBox(height: 4),
                      Text(
                        'Preparing artwork and queue state.',
                        style: type.caption,
                      ),
                    ],
                  ),
                  VoxSystemStateKind.offline => _RecoveryCard(
                    icon: Icons.wifi_off,
                    tone: colors.surface,
                    title: 'You are offline',
                    body: 'Downloaded playlists still play cleanly. Everything else returns once you reconnect.',
                    actionLabel: 'Open library',
                    onAction: () => context.go('/library'),
                  ),
                  VoxSystemStateKind.error => _RecoveryCard(
                    icon: Icons.error_outline,
                    tone: colors.error.withValues(alpha: 0.14),
                    title: 'Could not reach server',
                    body: 'Your queue and likes stay saved locally. Check your connection and try again.',
                    actionLabel: 'Try again',
                    onAction: () => ref
                        .read(playerControllerProvider.notifier)
                        .notify('Retrying connection'),
                  ),
                  VoxSystemStateKind.emptyLibrary => _RecoveryCard(
                    icon: Icons.library_music_outlined,
                    tone: colors.surface,
                    title: 'Your library is empty',
                    body: 'Heart any track or save a playlist to build your Listening Room.',
                    actionLabel: 'Browse search',
                    onAction: () => context.go('/search'),
                  ),
                  VoxSystemStateKind.noResults => _RecoveryCard(
                    icon: Icons.search_off,
                    tone: colors.surface,
                    title: 'No matching tracks',
                    body: 'Try fewer words, check the spelling, or browse a mood in Search.',
                    actionLabel: 'Back to search',
                    onAction: () => context.go('/search'),
                  ),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RecoveryCard extends StatelessWidget {
  const new({
    required this.icon,
    required this.tone,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final Color tone;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: tone,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.line),
            ),
            child: Icon(icon, size: 32, color: colors.text),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: type.title),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: type.body.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    );
  }
}
