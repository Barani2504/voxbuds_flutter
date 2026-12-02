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
        title: Text(_tab.label, style: type.title),
        actions: [
          IconButton(
            tooltip: 'Add friend',
            onPressed: () => unawaited(context.push('/add-friend')),
            icon: const Icon(Icons.person_add_outlined),
          ),
        ],
      ),
      body: AuroraBackdrop(
        calmLevel: motion.effectiveLevel,
        isDark: isDark,
        child: ListView(
          padding: const EdgeInsets.all(16),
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
                  if (!chatsState.contactSyncAllowed)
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
                                  onPressed: () => playerController.notify(
                                    'Contact matching stays off. Use invite codes anytime.',
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  VoxGlass.pill(
                    blurSigma: 14,
                    darkOverlay: false,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      onChanged: (value) => setState(() => _query = value),
                      style: type.body,
                      decoration: InputDecoration(
                        hintText: 'Search name or @username',
                        hintStyle: type.caption,
                        prefixIcon: Icon(Icons.search, color: colors.muted),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final friend in friends)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PressSquish(
                        onTap: () {
                          final matchingThread = chatsState.threads
                              .where((t) => t.friendId == friend.id)
                              .firstOrNull;
                          final targetId = matchingThread?.id ?? 'c1';
                          unawaited(context.push('/chats/thread/$targetId'));
                        },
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
                                  gradient: friend.crew.gradient,
                                ),
                                child: PresenceOrb(
                                  name: friend.name,
                                  crewColor: friend.crew.color,
                                  labelColor: friend.crew.contrastLabel,
                                  glyph: friend.crew.glyph,
                                  size: 42,
                                  liveAmbientEnabled: false,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(friend.name, style: type.bodyStrong),
                                    Text(
                                      '${friend.online ? 'Online' : 'Offline'}, ${friend.matchPercent}% match',
                                      style: type.caption.copyWith(
                                        color: friend.online
                                            ? colors.cyan
                                            : colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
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
