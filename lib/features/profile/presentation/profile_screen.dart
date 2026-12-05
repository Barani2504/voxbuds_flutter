import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/share/share_card_exporter.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// User Profile screen aligned to React `Profile` (`tcX6jK5DwGip8TAoKxuBD7.frame`):
/// Centered avatar in `.vb-grad` ring, follower/following/Buds counts,
/// `Edit profile` & `Share` glass pills, `Your month` / `Your year` raised card
/// with giant `VoxGradientText` minutes + top artist bars, crew selector pills,
/// and 2-column square public playlist grid.
class ProfileScreen extends ConsumerStatefulWidget {
  /// Creates a [ProfileScreen].
  const new({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final GlobalKey _stickerBoundaryKey = GlobalKey();
  bool _yearPeriod = false;

  Future<void> _showEditProfileDialog() async {
    final profile = ref.read(userProfileControllerProvider);
    final nameCtrl = TextEditingController(text: profile.displayName);
    final bioCtrl = TextEditingController(text: profile.bio);
    final colors = context.voxColors;
    final type = context.voxType;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.raised,
        title: Text('Edit profile', style: type.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Display name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bioCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Bio'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          VoxAuroraButton(
            label: 'Save',
            height: 40,
            onPressed: () {
              ref
                  .read(userProfileControllerProvider.notifier)
                  .updateProfile(displayName: nameCtrl.text, bio: bioCtrl.text);
              Navigator.of(dialogContext).pop();
            },
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    bioCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final profile = ref.watch(userProfileControllerProvider);
    final profileController = ref.read(userProfileControllerProvider.notifier);
    final playerController = ref.read(playerControllerProvider.notifier);
    final libraryState = ref.watch(libraryControllerProvider);

    final playerState = ref.watch(playerControllerProvider);
    final publicPlaylists = libraryState.playlists
        .where(
          (p) =>
              (p.ownerId == profile.id || p.ownerId == 'me') &&
              p.privacy != PlaylistPrivacy.privateOnly,
        )
        .toList();
    final playedMinutes =
        playerState.likedIds.length * 4 + libraryState.playlists.length * 12;
    final minutes = _yearPeriod ? '${playedMinutes * 6}' : '$playedMinutes';
    final topArtists = catalog.artists.take(4).toList();
    final topGenre = topArtists.isNotEmpty
        ? topArtists.first.genre
        : 'Live Discovery';
    final mostPlayed =
        playerState.currentSong?.title ??
        (catalog.songs.isNotEmpty
            ? catalog.songs.first.title
            : 'No tracks yet');

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final motion = ref.watch(motionLevelProvider);

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left, size: 28),
        ),
        actions: [
          IconButton(
            tooltip: 'Invite code',
            onPressed: () => unawaited(context.push('/add-friend')),
            icon: const Icon(Icons.qr_code_2),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => unawaited(context.push('/settings')),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: AuroraBackdrop(
        tintColor: profile.crew.color,
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            voxHorizontalInset(context, minPadding: 20, maxWidth: 720),
            4,
            voxHorizontalInset(context, minPadding: 20, maxWidth: 720),
            40,
          ),
          children: [
            RepaintBoundary(
              key: _stickerBoundaryKey,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: VoxPalette.auroraCyanStops,
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.bg,
                      ),
                      child: VoxAvatar(
                        name: profile.displayName,
                        color: profile.crew.color,
                        size: 102,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    profile.displayName,
                    style: type.display.copyWith(fontSize: 30),
                  ),
                  Text(
                    '@${profile.username}',
                    style: type.caption.copyWith(color: colors.muted),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    profile.bio,
                    textAlign: TextAlign.center,
                    style: type.body,
                  ),
                  const SizedBox(height: 12),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _StatInline(value: '1.3K', label: 'followers'),
                      SizedBox(width: 18),
                      _StatInline(value: '312', label: 'following'),
                      SizedBox(width: 18),
                      _StatInline(value: '10', label: 'Buds'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                VoxGlassButton(
                  label: 'Edit profile',
                  icon: Icons.edit_outlined,
                  height: 40,
                  onPressed: _showEditProfileDialog,
                ),
                const SizedBox(width: 10),
                VoxGlassButton(
                  label: 'Share',
                  icon: Icons.share_outlined,
                  height: 40,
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
                ),
              ],
            ),
            const SizedBox(height: 22),

            // Stats card (matching React "Your March")
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.raised,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _yearPeriod ? 'Your year so far' : 'Your March',
                          style: type.title,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _PeriodPill(
                              label: 'Month',
                              active: !_yearPeriod,
                              onTap: () => setState(() => _yearPeriod = false),
                            ),
                            _PeriodPill(
                              label: 'Year',
                              active: _yearPeriod,
                              onTap: () => setState(() => _yearPeriod = true),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  VoxGradientText(
                    minutes,
                    style: type.display.copyWith(fontSize: 52, height: 1.05),
                  ),
                  Text('minutes listened', style: type.caption),
                  const SizedBox(height: 10),
                  RichText(
                    text: TextSpan(
                      style: type.caption,
                      children: [
                        const TextSpan(text: 'Top genre '),
                        TextSpan(
                          text: topGenre,
                          style: type.bodyStrong.copyWith(fontSize: 13),
                        ),
                        const TextSpan(text: '\nMost-played song '),
                        TextSpan(
                          text: mostPlayed,
                          style: type.bodyStrong.copyWith(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Top artists', style: type.caption),
                  const SizedBox(height: 8),
                  for (var i = 0; i < topArtists.length; i++)
                    Builder(
                      builder: (context) {
                        final artist = topArtists[i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 20,
                                child: Text('${i + 1}', style: type.caption),
                              ),
                              VoxAvatar(
                                name: artist.name,
                                color: artist.crew.color,
                                size: 32,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  artist.name,
                                  style: type.bodyStrong,
                                ),
                              ),
                              SizedBox(
                                width: 92,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(999),
                                  child: Stack(
                                    children: [
                                      Container(height: 6, color: colors.line),
                                      FractionallySizedBox(
                                        widthFactor: (1.0 - i * 0.18).clamp(
                                          0.2,
                                          1.0,
                                        ),
                                        child: Container(
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            gradient: LinearGradient(
                                              colors:
                                                  VoxPalette.auroraCyanStops,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),

            // Crew color selector (compact circular dots)
            Text('Crew color', style: type.sectionTitle),
            const SizedBox(height: 4),
            Text(
              'Sets your avatar, Echo pins, and Live room color.',
              style: type.caption,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final crew in CrewIdentity.values)
                  PressSquish(
                    onTap: () => profileController.setCrew(crew),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        color: profile.crew == crew
                            ? crew.color.withValues(alpha: 0.22)
                            : colors.surface,
                        border: Border.all(
                          color: profile.crew == crew
                              ? crew.color
                              : colors.line,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: crew.gradient,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            crew.label,
                            style: type.caption.copyWith(color: colors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 24),

            Text('Public playlists', style: type.sectionTitle),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: publicPlaylists.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 14,
                childAspectRatio: 0.82,
              ),
              itemBuilder: (context, index) {
                final playlist = publicPlaylists[index];
                return PressSquish(
                  onTap: () => unawaited(
                    context.push('/library/playlist/${playlist.id}'),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: SonicFingerprintArt(
                            seedId: playlist.id,
                            size: 180,
                            radius: 20,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        playlist.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyStrong,
                      ),
                      Text(
                        '${playlist.songIds.length} songs',
                        style: type.caption,
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatInline extends StatelessWidget {
  const new({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return RichText(
      text: TextSpan(
        style: type.body.copyWith(fontSize: 13.5),
        children: [
          TextSpan(
            text: '$value ',
            style: type.bodyStrong.copyWith(color: colors.ink, fontSize: 14),
          ),
          TextSpan(
            text: label,
            style: type.caption.copyWith(color: colors.muted),
          ),
        ],
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const new({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? colors.raised : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: type.caption.copyWith(
            color: active ? colors.ink : colors.muted,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
