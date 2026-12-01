import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/core/l10n/generated/app_localizations.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/song_row.dart';

/// Home landing surface for Phase 2 before full Home/Daily Drop features land in Phase 3.
class HomePlaceholderScreen extends ConsumerWidget {
  /// Creates a [HomePlaceholderScreen].
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flavor = ref.watch(appFlavorProvider);
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final jumpTracks = catalog.songs.take(6).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            Row(
              children: [
                const SonicFingerprintArt(seedId: 'voxbuds_seed', size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.appTitle, style: type.display),
                      Text(
                        l10n.tagline,
                        style: type.body.copyWith(color: colors.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              flavor.applicationId,
              style: type.caption.copyWith(color: colors.muted),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Listening Room player ready', style: type.title),
                  const SizedBox(height: 6),
                  Text(
                    'Jump into the full player, kinetic lyrics, or editable queue from here or by tapping the Vox Orb.',
                    style: type.body.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: () => context.push('/now-playing'),
                        child: const Text('Open player'),
                      ),
                      OutlinedButton(
                        onPressed: () => context.push('/lyrics'),
                        child: const Text('Open lyrics'),
                      ),
                      OutlinedButton(
                        onPressed: () => context.push('/queue'),
                        child: const Text('Open queue'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text('Jump back in', style: type.title),
            const SizedBox(height: 8),
            for (final song in jumpTracks)
              SongRow(
                song: song,
                contextSongIds: jumpTracks.map((s) => s.id).toList(),
                contextName: 'Jump back in',
              ),
          ],
        ),
      ),
    );
  }
}
