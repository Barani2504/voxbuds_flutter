import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';

/// Create Playlist view aligned to React `CreatePlaylist` (`saMBdA5NSYyc4sVneuvixH.frame`):
/// Live cover generator, display title field, 2-column `Who can listen` privacy
/// options (`Private`, `Friends only`, `Invite-only`, `Public`), invite code
/// card (`RT25-QX`), and Aurora primary CTA.
class CreatePlaylistScreen extends ConsumerStatefulWidget {
  /// Creates a [CreatePlaylistScreen].
  const new({super.key});

  @override
  ConsumerState<CreatePlaylistScreen> createState() =>
      _CreatePlaylistScreenState();
}

class _CreatePlaylistScreenState extends ConsumerState<CreatePlaylistScreen> {
  final TextEditingController _nameController = TextEditingController();
  PlaylistPrivacy _privacy = PlaylistPrivacy.friendsOnly;
  int _coverIndex = 0;

  static const List<List<CrewIdentity>> _coverPalettes = [
    [CrewIdentity.orchid, CrewIdentity.rose, CrewIdentity.sky],
    [CrewIdentity.sky, CrewIdentity.lagoon, CrewIdentity.orchid],
    [CrewIdentity.persimmon, CrewIdentity.marigold, CrewIdentity.rose],
    [CrewIdentity.moss, CrewIdentity.lagoon, CrewIdentity.sky],
    [CrewIdentity.rose, CrewIdentity.orchid, CrewIdentity.marigold],
  ];

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final palette = _coverPalettes[_coverIndex % _coverPalettes.length];
    final coverTitle = _nameController.text.trim().isEmpty
        ? 'Untitled'
        : _nameController.text.trim();

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left, size: 28),
        ),
        title: Text('New playlist', style: type.title),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          voxHorizontalInset(context, minPadding: 20, maxWidth: 620),
          12,
          voxHorizontalInset(context, minPadding: 20, maxWidth: 620),
          36,
        ),
        children: [
          Center(
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.bottomLeft,
                  children: [
                    SonicFingerprintArt(
                      seedId: 'create_$_coverIndex',
                      paletteOverride: palette.map((c) => c.color).toList(),
                      shapeIndex: _coverIndex % 5,
                      size: 208,
                      radius: 28,
                      showShadow: true,
                    ),
                    Positioned(
                      left: 14,
                      right: 14,
                      bottom: 12,
                      child: Text(
                        coverTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodyStrong.copyWith(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 240,
                  child: Row(
                    children: [
                      Expanded(
                        child: VoxGlassButton(
                          label: 'Upload',
                          icon: Icons.upload_outlined,
                          height: 42,
                          onPressed: () => ref
                              .read(playerControllerProvider.notifier)
                              .notify('Choose a cover photo from your device'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: VoxGlassButton(
                          label: 'Generate',
                          icon: Icons.auto_fix_high_outlined,
                          height: 42,
                          onPressed: () => setState(() => _coverIndex++),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text('Name', style: type.caption.copyWith(color: colors.muted)),
          TextField(
            controller: _nameController,
            onChanged: (_) => setState(() {}),
            style: type.title,
            decoration: InputDecoration(
              hintText: 'My playlist #9',
              hintStyle: type.title.copyWith(color: colors.faint),
              enabledBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: colors.line, width: 2),
              ),
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: colors.link, width: 2),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Who can listen',
            style: type.caption.copyWith(color: colors.muted),
          ),
          const SizedBox(height: 10),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              for (final option in const [
                (
                  PlaylistPrivacy.privateOnly,
                  Icons.lock_outline,
                  'Only you can see or play it',
                ),
                (
                  PlaylistPrivacy.friendsOnly,
                  Icons.group_outlined,
                  'Visible to your Buds circle',
                ),
                (
                  PlaylistPrivacy.inviteOnly,
                  Icons.vpn_key_outlined,
                  'Shareable via invite code',
                ),
                (
                  PlaylistPrivacy.public,
                  Icons.public_outlined,
                  'Open on your profile',
                ),
              ])
                PressSquish(
                  onTap: () => setState(() => _privacy = option.$1),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _privacy == option.$1
                          ? colors.brand.withValues(alpha: 0.14)
                          : colors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _privacy == option.$1
                            ? colors.link
                            : colors.line,
                        width: _privacy == option.$1 ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          option.$2,
                          size: 18,
                          color: _privacy == option.$1
                              ? colors.link
                              : colors.muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                option.$1.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.bodyStrong.copyWith(fontSize: 13.5),
                              ),
                              Text(
                                option.$3,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: type.caption.copyWith(fontSize: 11),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          if (_privacy == PlaylistPrivacy.inviteOnly) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.raised,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Invite code', style: type.caption),
                        Text(
                          'RT25-QX',
                          style: type.title.copyWith(letterSpacing: 3),
                        ),
                      ],
                    ),
                  ),
                  VoxGlassButton(
                    label: 'Copy',
                    icon: Icons.copy,
                    height: 38,
                    onPressed: () => ref
                        .read(playerControllerProvider.notifier)
                        .notify('Invite code RT25-QX copied'),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 28),
          VoxAuroraButton(
            label: 'Create playlist',
            expand: true,
            onPressed: () {
              final created = ref
                  .read(libraryControllerProvider.notifier)
                  .createPlaylist(
                    title: _nameController.text,
                    privacy: _privacy,
                    crewColors: palette,
                    shapeIndex: _coverIndex % 5,
                  );
              context.pushReplacement('/library/playlist/${created.id}');
            },
          ),
        ],
      ),
    );
  }
}
