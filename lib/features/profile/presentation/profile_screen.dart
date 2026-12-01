import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/share/share_card_exporter.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// User Profile screen with changeable Crew identity color/glyph, listening
/// stats (`Month` / `Year`), public playlists, and Sonic Fingerprint sticker export.
class ProfileScreen extends ConsumerStatefulWidget {
  /// Creates a [ProfileScreen].
  const new({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final GlobalKey _stickerBoundaryKey = GlobalKey();
  bool _yearPeriod = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final profile = ref.watch(userProfileControllerProvider);
    final profileController = ref.read(userProfileControllerProvider.notifier);
    final playerController = ref.read(playerControllerProvider.notifier);
    final libraryState = ref.watch(libraryControllerProvider);

    final publicPlaylists = libraryState.playlists
        .where(
          (p) => p.ownerId == 'me' && p.privacy != PlaylistPrivacy.privateOnly,
        )
        .toList();
    final minutes = _yearPeriod ? 31820 : 2140;
    final topArtistIds = _yearPeriod
        ? const ['a4', 'a1', 'a2', 'a5']
        : const ['a1', 'a4', 'a10', 'a2'];

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left),
        ),
        title: Text('Profile', style: type.title),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => unawaited(context.push('/settings')),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          RepaintBoundary(
            key: _stickerBoundaryKey,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colors.raised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.line),
              ),
              child: Row(
                children: [
                  PresenceOrb(
                    name: profile.displayName,
                    crewColor: profile.crew.color,
                    labelColor: profile.crew.contrastLabel,
                    glyph: profile.crew.glyph,
                    size: 72,
                    liveAmbientEnabled: false,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(profile.displayName, style: type.display),
                        Text('@${profile.username}', style: type.caption),
                        const SizedBox(height: 6),
                        Text(profile.bio, style: type.body),
                        const SizedBox(height: 8),
                        SonicFingerprintArt(
                          seedId: '${profile.username}_${profile.crew.name}',
                          size: 40,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  final ok = await ShareCardExporter.exportAndShare(
                    boundaryKey: _stickerBoundaryKey,
                    fileName: 'voxbuds_sonic_fingerprint_${profile.username}',
                    shareText:
                        'Add @${profile.username} on VoxBuds using code ${profile.inviteCode}',
                    deepLink: 'https://voxbuds.app/i/${profile.inviteCode}',
                  );
                  if (ok) {
                    playerController.notify(
                      'Sonic Fingerprint sticker exported',
                    );
                  }
                },
                icon: const Icon(Icons.ios_share, size: 18),
                label: const Text('Share Sonic Fingerprint'),
              ),
              OutlinedButton(
                onPressed: () => unawaited(context.push('/add-friend')),
                child: const Text('Invite code'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text('Crew color and glyph', style: type.title),
          const SizedBox(height: 4),
          Text(
            'Sets your avatar, Echo pins, and Live room takeover color.',
            style: type.caption,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final crew in CrewIdentity.values)
                ChoiceChip(
                  avatar: CircleAvatar(
                    backgroundColor: crew.color,
                    child: Text(
                      crew.letterCode,
                      style: type.caption.copyWith(
                        color: crew.contrastLabel,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  label: Text(crew.label),
                  selected: profile.crew == crew,
                  onSelected: (_) => profileController.setCrew(crew),
                ),
            ],
          ),
          const SizedBox(height: 24),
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _yearPeriod ? 'Your year so far' : 'Your month',
                        style: type.title,
                      ),
                    ),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Month')),
                        ButtonSegment(value: true, label: Text('Year')),
                      ],
                      selected: {_yearPeriod},
                      onSelectionChanged: (sel) =>
                          setState(() => _yearPeriod = sel.first),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text('$minutes', style: type.display),
                Text('minutes listened', style: type.caption),
                const SizedBox(height: 14),
                Text('Top artists', style: type.bodyStrong),
                const SizedBox(height: 8),
                for (var i = 0; i < topArtistIds.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text('${i + 1}', style: type.caption),
                        ),
                        Expanded(
                          child: Text(
                            catalog.artistById(topArtistIds[i]).name,
                            style: type.body,
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: LinearProgressIndicator(
                            value: (1.0 - i * 0.18).clamp(0.2, 1.0),
                            color: profile.crew.color,
                            backgroundColor: colors.line,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Public playlists', style: type.title),
          const SizedBox(height: 8),
          for (final playlist in publicPlaylists)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: SonicFingerprintArt(seedId: playlist.id, size: 48),
              title: Text(playlist.title, style: type.bodyStrong),
              subtitle: Text(
                '${playlist.privacy.label}, ${playlist.songIds.length} songs',
                style: type.caption,
              ),
              onTap: () =>
                  unawaited(context.push('/library/playlist/${playlist.id}')),
            ),
        ],
      ),
    );
  }
}
