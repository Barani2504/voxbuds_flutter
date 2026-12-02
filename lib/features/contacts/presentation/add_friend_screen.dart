import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/share/share_card_exporter.dart';
import 'package:voxbuds/core/theme/sonic_fingerprint_art.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// AddFriend + Sound Sigil invite art + 8-char unambiguous expiring invite code
/// + QR generator + deep link share card export.
class AddFriendScreen extends ConsumerStatefulWidget {
  /// Creates an [AddFriendScreen].
  const new({super.key});

  @override
  ConsumerState<AddFriendScreen> createState() => _AddFriendScreenState();
}

class _AddFriendScreenState extends ConsumerState<AddFriendScreen> {
  final TextEditingController _codeController = TextEditingController();
  final GlobalKey _sigilBoundaryKey = GlobalKey();
  String _searchQuery = '';
  String? _codeError;
  String? _redeemedName;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  void _redeemCode() {
    final normalized = InviteCodeCodec.normalize(_codeController.text);
    final redeemed = ref
        .read(chatsControllerProvider.notifier)
        .redeemInviteCode(normalized);
    if (redeemed == null) {
      setState(() {
        _codeError =
            'Enter 8 unambiguous characters (2-9 and A-Z excluding O, I, L).';
        _redeemedName = null;
      });
      return;
    }
    setState(() {
      _codeError = null;
      _redeemedName = redeemed;
      _codeController.clear();
    });
    ref
        .read(playerControllerProvider.notifier)
        .notify('Connected with $redeemed');
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final profile = ref.watch(userProfileControllerProvider);
    final profileController = ref.read(userProfileControllerProvider.notifier);
    final chatsState = ref.watch(chatsControllerProvider);
    final chatsController = ref.read(chatsControllerProvider.notifier);
    final playerController = ref.read(playerControllerProvider.notifier);

    final deepLink = 'https://voxbuds.app/i/${profile.inviteCode}';
    final q = _searchQuery.trim().toLowerCase();
    final suggested = chatsState.suggestedFriends
        .where(
          (p) =>
              q.isEmpty ||
              p.name.toLowerCase().contains(q) ||
              p.username.toLowerCase().contains(q),
        )
        .toList();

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
        title: Text('Add friends', style: type.title),
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            RepaintBoundary(
              key: _sigilBoundaryKey,
              child: PrismGlass(
                borderRadius: 26,
                glowColor: VoxPalette.violet,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SonicFingerprintArt(
                          seedId: profile.inviteCode,
                          size: 56,
                          radius: 16,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Sound Sigil invite',
                                style: type.title,
                              ),
                              Text(
                                '@${profile.username}, expires in 24 hours',
                                style: type.caption,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: QrImageView(
                            data: deepLink,
                            size: 96,
                            eyeStyle: const QrEyeStyle(
                              eyeShape: QrEyeShape.square,
                              color: Color(0xFF17122B),
                            ),
                            dataModuleStyle: const QrDataModuleStyle(
                              dataModuleShape: QrDataModuleShape.square,
                              color: Color(0xFF17122B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Invite code',
                                style: type.caption.copyWith(
                                  color: colors.link,
                                ),
                              ),
                              const SizedBox(height: 4),
                              SelectableText(
                                profile.inviteCode,
                                style: type.display,
                              ),
                              const SizedBox(height: 4),
                              Text(deepLink, style: type.caption),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                VoxAuroraButton(
                  label: 'Copy code',
                  icon: Icons.copy,
                  height: 44,
                  onPressed: () {
                    unawaited(
                      Clipboard.setData(
                        ClipboardData(text: profile.inviteCode),
                      ),
                    );
                    playerController.notify('Copied ${profile.inviteCode}');
                  },
                ),
                VoxGlassButton(
                  label: 'Share Sound Sigil',
                  icon: Icons.share_outlined,
                  height: 44,
                  onPressed: () async {
                    final ok = await ShareCardExporter.exportAndShare(
                      boundaryKey: _sigilBoundaryKey,
                      fileName: 'voxbuds_sound_sigil_${profile.inviteCode}',
                      shareText:
                          'Join me in a VoxBuds listening session with code ${profile.inviteCode}',
                      deepLink: deepLink,
                    );
                    if (ok) {
                      playerController.notify('Sound Sigil invite shared');
                    }
                  },
                ),
                VoxGlassButton(
                  label: 'New code',
                  height: 44,
                  onPressed: profileController.regenerateInviteCode,
                ),
              ],
            ),
            if (_redeemedName != null) ...[
              const SizedBox(height: 16),
              VoxGlass.readable(
                borderRadius: 20,
                glowColor: VoxPalette.cyan,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$_redeemedName joined from your invite code.',
                        style: type.bodyStrong,
                      ),
                    ),
                    VoxAuroraButton(
                      label: 'Open chats',
                      height: 40,
                      onPressed: () => context.go('/chats'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text("Redeem a friend's code", style: type.title),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: InviteCodeCodec.length,
                    onSubmitted: (_) => _redeemCode(),
                    decoration: InputDecoration(
                      hintText: '8-character code',
                      errorText: _codeError,
                      filled: true,
                      fillColor: colors.glassFill,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                VoxAuroraButton(
                  label: 'Redeem',
                  height: 52,
                  onPressed: _redeemCode,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Suggested people', style: type.title),
            const SizedBox(height: 10),
            VoxGlass.pill(
              blurSigma: 14,
              darkOverlay: false,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                onChanged: (value) => setState(() => _searchQuery = value),
                style: type.body,
                decoration: InputDecoration(
                  hintText: 'Filter suggestions',
                  hintStyle: type.caption,
                  prefixIcon: Icon(Icons.search, color: colors.muted),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(height: 10),
            for (final person in suggested)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: VoxGlass.readable(
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: person.crew.gradient,
                        ),
                        child: PresenceOrb(
                          name: person.name,
                          crewColor: person.crew.color,
                          labelColor: person.crew.contrastLabel,
                          glyph: person.crew.glyph,
                          size: 42,
                          liveAmbientEnabled: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(person.name, style: type.bodyStrong),
                            Text(
                              '${person.mutualFriends} mutual friends, ${person.matchPercent}% match',
                              style: type.caption,
                            ),
                          ],
                        ),
                      ),
                      if (chatsState.sentRequests.any((r) => r.id == person.id))
                        Text(
                          'Sent',
                          style: type.caption.copyWith(color: colors.cyan),
                        )
                      else
                        VoxGlassButton(
                          label: 'Add friend',
                          height: 38,
                          onPressed: () {
                            chatsController.sendFriendRequest(person);
                            playerController.notify(
                              'Friend request sent to ${person.name}',
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
