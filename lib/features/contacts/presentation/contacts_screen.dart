import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

enum _ContactsTab {
  contacts('Contacts'),
  requests('Requests'),
  blocked('Blocked');

  new(this.label);

  final String label;
}

/// Friends, friend requests, blocked users, and opt-in hashed contact matching.
class ContactsScreen extends ConsumerStatefulWidget {
  /// Creates a [ContactsScreen].
  const new({super.key, this.initialPanel = 'contacts'});

  /// Initial tab (`contacts`, `requests`, or `blocked`).
  final String initialPanel;

  @override
  ConsumerState<ContactsScreen> createState() => _ContactsScreenState();
}

class _ContactsScreenState extends ConsumerState<ContactsScreen> {
  late _ContactsTab _tab;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _tab = switch (widget.initialPanel) {
      'requests' => _ContactsTab.requests,
      'blocked' => _ContactsTab.blocked,
      _ => _ContactsTab.contacts,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final chatsState = ref.watch(chatsControllerProvider);
    final chatsController = ref.read(chatsControllerProvider.notifier);
    final playerController = ref.read(playerControllerProvider.notifier);

    final q = _query.trim().toLowerCase();
    final blockedIds = chatsState.blockedUsers.map((b) => b.id).toSet();
    final friends = catalog.friends
        .where((f) => !blockedIds.contains(f.id))
        .where(
          (f) =>
              q.isEmpty ||
              f.name.toLowerCase().contains(q) ||
              f.username.toLowerCase().contains(q),
        )
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final profile = ref.watch(userProfileControllerProvider);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final motion = ref.watch(motionLevelProvider);
    final showSyncPrompt =
        widget.initialPanel == 'sync' && !chatsState.contactSyncAllowed;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left, size: 28),
        ),
        title: Text(
          switch (_tab) {
            _ContactsTab.contacts => 'Select contact',
            _ContactsTab.requests => 'Friend requests',
            _ContactsTab.blocked => 'Blocked',
          },
          style: type.title,
        ),
        actions: [
          if (_tab == _ContactsTab.contacts && !showSyncPrompt)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${friends.length} Buds',
                  style: type.caption.copyWith(color: colors.muted),
                ),
              ),
            ),
        ],
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: ListView(
          padding: EdgeInsets.symmetric(
            horizontal: voxHorizontalInset(
              context,
              minPadding: 16,
              maxWidth: 720,
            ),
            vertical: 16,
          ),
          children: [
            Row(
              children: [
                for (final tab in _ContactsTab.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: PressSquish(
                      onTap: () => setState(() => _tab = tab),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: _tab == tab
                              ? colors.auroraButtonGradient
                              : null,
                          color: _tab == tab ? null : colors.glassFill,
                          border: Border.all(
                            color: _tab == tab
                                ? Colors.transparent
                                : colors.line,
                          ),
                        ),
                        child: Text(
                          tab == _ContactsTab.requests &&
                                  chatsState.incomingRequests.isNotEmpty
                              ? '${tab.label} (${chatsState.incomingRequests.length})'
                              : tab.label,
                          style: type.caption.copyWith(
                            color: _tab == tab ? Colors.white : colors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            switch (_tab) {
              _ContactsTab.contacts => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showSyncPrompt)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: VoxGlass.readable(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Find friends from contacts',
                              style: type.title,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Phone numbers are matched as one-way hashes on your device and never stored in plain text.',
                              style: type.body.copyWith(color: colors.muted),
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                VoxAuroraButton(
                                  label: 'Allow contacts',
                                  height: 42,
                                  onPressed: () {
                                    chatsController.setContactSyncAllowed(true);
                                    playerController.notify(
                                      'Found 3 contacts on VoxBuds',
                                    );
                                  },
                                ),
                                VoxGlassButton(
                                  label: 'Not now',
                                  height: 42,
                                  onPressed: () => chatsController
                                      .setContactSyncAllowed(true),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: colors.raised,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: TextField(
                        onChanged: (value) => setState(() => _query = value),
                        style: type.body,
                        decoration: InputDecoration(
                          hintText: 'Search name or @username',
                          hintStyle: type.caption.copyWith(color: colors.faint),
                          prefixIcon: Icon(
                            Icons.search,
                            size: 19,
                            color: colors.faint,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 13,
                          ),
                        ),
                      ),
                    ),
                    if (q.isEmpty) ...[
                      const SizedBox(height: 12),
                      for (final action in [
                        (
                          Icons.group_outlined,
                          'New group',
                          () => unawaited(context.push('/chats/thread/c2')),
                        ),
                        (
                          Icons.workspaces_outline,
                          'New community',
                          () => unawaited(context.push('/chats')),
                        ),
                        (
                          Icons.alternate_email,
                          'Add friend by username',
                          () => unawaited(context.push('/add-friend')),
                        ),
                        (
                          Icons.qr_code_scanner,
                          'Add by Sound Sigil code',
                          () => unawaited(context.push('/add-friend')),
                        ),
                        (
                          Icons.link,
                          'Invite via link or QR',
                          () => playerController.notify(
                            'Invite link copied: vox.bud/i/${profile.inviteCode}',
                          ),
                        ),
                      ])
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: action.$3,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: colors.raised,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    action.$1,
                                    size: 19,
                                    color: colors.link,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Text(
                                  action.$2,
                                  style: type.bodyStrong.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Buds on VoxBuds',
                      style: type.caption.copyWith(
                        fontSize: 12,
                        color: colors.faint,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final friend in friends)
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          final matchingThread = chatsState.threads
                              .where((t) => t.friendId == friend.id)
                              .firstOrNull;
                          final targetId = matchingThread?.id ?? 'c1';
                          unawaited(context.push('/chats/thread/$targetId'));
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 9,
                          ),
                          child: Row(
                            children: [
                              VoxAvatar(
                                name: friend.name,
                                color: friend.crew.color,
                                size: 44,
                                online: friend.online,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(friend.name, style: type.bodyStrong),
                                    Text(
                                      '${friend.online ? (friend.listeningSongId != null ? 'Listening now' : 'Online') : 'Last seen recently'} · ${friend.matchPercent}% taste match',
                                      style: type.caption.copyWith(
                                        color: colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
              _ContactsTab.requests => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (chatsState.incomingRequests.isEmpty)
                    Text(
                      'No pending friend requests right now.',
                      style: type.body.copyWith(color: colors.muted),
                    )
                  else
                    for (final req in chatsState.incomingRequests)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: VoxGlass.readable(
                          borderRadius: 18,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(1.5),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: req.crew.gradient,
                                ),
                                child: PresenceOrb(
                                  name: req.name,
                                  crewColor: req.crew.color,
                                  labelColor: req.crew.contrastLabel,
                                  glyph: req.crew.glyph,
                                  size: 42,
                                  liveAmbientEnabled: false,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(req.name, style: type.bodyStrong),
                                    Text(
                                      '${req.mutualFriends} mutual friends, ${req.matchPercent}% match',
                                      style: type.caption,
                                    ),
                                  ],
                                ),
                              ),
                              VoxGlassButton(
                                label: 'Decline',
                                height: 38,
                                onPressed: () =>
                                    chatsController.declineRequest(req.id),
                              ),
                              const SizedBox(width: 8),
                              VoxAuroraButton(
                                label: 'Accept',
                                height: 38,
                                horizontalPadding: 14,
                                onPressed: () {
                                  chatsController.acceptRequest(req.id);
                                  playerController.notify(
                                    'Added ${req.name} as a friend',
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
              _ContactsTab.blocked => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (chatsState.blockedUsers.isEmpty)
                    Text(
                      'No blocked accounts.',
                      style: type.body.copyWith(color: colors.muted),
                    )
                  else
                    for (final blocked in chatsState.blockedUsers)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: VoxGlass.readable(
                          borderRadius: 18,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              PresenceOrb(
                                name: blocked.name,
                                crewColor: blocked.crew.color,
                                labelColor: blocked.crew.contrastLabel,
                                glyph: blocked.crew.glyph,
                                size: 44,
                                liveAmbientEnabled: false,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(blocked.name, style: type.bodyStrong),
                                    Text(
                                      '@${blocked.username}',
                                      style: type.caption,
                                    ),
                                  ],
                                ),
                              ),
                              VoxGlassButton(
                                label: 'Unblock',
                                height: 38,
                                onPressed: () =>
                                    chatsController.unblockUser(blocked.id),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            },
          ],
        ),
      ),
    );
  }
}
