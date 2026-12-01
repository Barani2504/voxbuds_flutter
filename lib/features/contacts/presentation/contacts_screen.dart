import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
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

    return Scaffold(
      appBar: AppBar(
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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              for (final tab in _ContactsTab.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    label: Text(
                      tab == _ContactsTab.requests &&
                              chatsState.incomingRequests.isNotEmpty
                          ? '${tab.label} (${chatsState.incomingRequests.length})'
                          : tab.label,
                    ),
                    selected: _tab == tab,
                    onSelected: (_) => setState(() => _tab = tab),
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
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Find friends from contacts', style: type.title),
                        const SizedBox(height: 4),
                        Text(
                          'Phone numbers are matched as one-way hashes on your device and never stored in plain text.',
                          style: type.body.copyWith(color: colors.muted),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () {
                                chatsController.setContactSyncAllowed(true);
                                playerController.notify(
                                  'Found 3 contacts on VoxBuds',
                                );
                              },
                              child: const Text('Allow contacts'),
                            ),
                            OutlinedButton(
                              onPressed: () => playerController.notify(
                                'Contact matching stays off. Use invite codes anytime.',
                              ),
                              child: const Text('Not now'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Search name or @username',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                for (final friend in friends)
                  InkWell(
                    onTap: () {
                      final matchingThread = chatsState.threads
                          .where((t) => t.friendId == friend.id)
                          .firstOrNull;
                      final targetId = matchingThread?.id ?? 'c1';
                      unawaited(context.push('/chats/thread/$targetId'));
                    },
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 68),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: colors.line)),
                      ),
                      child: Row(
                        children: [
                          PresenceOrb(
                            name: friend.name,
                            crewColor: friend.crew.color,
                            labelColor: friend.crew.contrastLabel,
                            glyph: friend.crew.glyph,
                            size: 44,
                            liveAmbientEnabled: false,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(friend.name, style: type.bodyStrong),
                                Text(
                                  '${friend.online ? 'Online' : 'Offline'}, ${friend.matchPercent}% match',
                                  style: type.caption,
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
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: colors.line)),
                      ),
                      child: Row(
                        children: [
                          PresenceOrb(
                            name: req.name,
                            crewColor: req.crew.color,
                            labelColor: req.crew.contrastLabel,
                            glyph: req.crew.glyph,
                            size: 44,
                            liveAmbientEnabled: false,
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
                          OutlinedButton(
                            onPressed: () =>
                                chatsController.declineRequest(req.id),
                            child: const Text('Decline'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              chatsController.acceptRequest(req.id);
                              playerController.notify(
                                'Added ${req.name} as a friend',
                              );
                            },
                            child: const Text('Accept'),
                          ),
                        ],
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
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: colors.line)),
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
                          OutlinedButton(
                            onPressed: () =>
                                chatsController.unblockUser(blocked.id),
                            child: const Text('Unblock'),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          },
        ],
      ),
    );
  }
}
