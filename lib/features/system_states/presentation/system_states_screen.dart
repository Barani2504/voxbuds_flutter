import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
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

/// System states showcase & reusable error/empty/offline recovery cards
/// restyled in Midnight Violet Glass.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final motion = ref.watch(motionLevelProvider);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface.withValues(alpha: 0.72),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left),
        ),
        title: Text('System states', style: type.title),
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  for (final item in VoxSystemStateKind.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PressSquish(
                        onTap: () => setState(() => _kind = item),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: _kind == item
                                ? colors.auroraButtonGradient
                                : null,
                            color: _kind == item ? null : colors.glassFill,
                            border: Border.all(
                              color: _kind == item
                                  ? Colors.transparent
                                  : colors.line,
                            ),
                          ),
                          child: Text(
                            item.label,
                            style: type.caption.copyWith(
                              color: _kind == item ? Colors.white : colors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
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
                    VoxSystemStateKind.loading => VoxGlass.readable(
                      borderRadius: 26,
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: colors.cyan),
                          const SizedBox(height: 16),
                          Text('Loading VoxBuds', style: type.title),
                          const SizedBox(height: 4),
                          Text(
                            'Preparing artwork and queue state.',
                            style: type.caption,
                          ),
                        ],
                      ),
                    ),
                    VoxSystemStateKind.offline => _RecoveryCard(
                      icon: Icons.wifi_off,
                      tone: VoxPalette.violet,
                      title: 'You are offline',
                      body: 'Downloaded playlists still play cleanly. Everything else returns once you reconnect.',
                      actionLabel: 'Open library',
                      onAction: () => context.go('/library'),
                    ),
                    VoxSystemStateKind.error => _RecoveryCard(
                      icon: Icons.error_outline,
                      tone: colors.error,
                      title: 'Could not reach server',
                      body: 'Your queue and likes stay saved locally. Check your connection and try again.',
                      actionLabel: 'Try again',
                      onAction: () => ref
                          .read(playerControllerProvider.notifier)
                          .notify('Retrying connection'),
                    ),
                    VoxSystemStateKind.emptyLibrary => _RecoveryCard(
                      icon: Icons.library_music_outlined,
                      tone: VoxPalette.magenta,
                      title: 'Your library is empty',
                      body: 'Heart any track or save a playlist to build your library.',
                      actionLabel: 'Browse search',
                      onAction: () => context.go('/search'),
                    ),
                    VoxSystemStateKind.noResults => _RecoveryCard(
                      icon: Icons.search_off,
                      tone: VoxPalette.cyan,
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
      child: VoxGlass.readable(
        borderRadius: 26,
        glowColor: tone,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: tone.withValues(alpha: 0.45)),
              ),
              child: Icon(icon, size: 32, color: colors.ink),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: type.title),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: type.body.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 20),
            VoxAuroraButton(label: actionLabel, onPressed: onAction),
          ],
        ),
      ),
    );
  }
}
