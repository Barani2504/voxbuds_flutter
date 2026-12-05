import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/profile/presentation/profile_sheet.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Chats hub aligned to React `Chats` (`7ybCshQ8kceusfCdS6rSDw.frame`):
/// `VibeStatus` horizontal avatar rings at top, `VoxPills` filter bar,
/// clean borderless `Archived` & chat rows with live `VoxEqualizer` status +
/// `LIVE` magenta pill + gradient unread badges, and sleek `+` chat FAB
/// opening `NewChatSheet`.
class ChatsScreen extends ConsumerStatefulWidget {
  /// Creates a [ChatsScreen].
  const new({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  bool _searching = false;
  String _query = '';

  Future<void> _showNewChatSheet() async {
    final colors = context.voxColors;
    final type = context.voxType;
    final chatsState = ref.read(chatsControllerProvider);
    final chatsController = ref.read(chatsControllerProvider.notifier);
    final people = chatsState.suggestedFriends;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.92,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('New chat', style: type.title),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: colors.raised,
                      child: Icon(Icons.qr_code_scanner, color: colors.link),
                    ),
                    title: Text(
                      'Add friend by Sound Sigil',
                      style: type.bodyStrong,
                    ),
                    subtitle: Text(
                      'Scan QR or redeem invite code',
                      style: type.caption,
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(context.push('/add-friend'));
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: colors.raised,
                      child: Icon(Icons.group_add_outlined, color: colors.cyan),
                    ),
                    title: Text(
                      'Contacts and requests',
                      style: type.bodyStrong,
                    ),
                    subtitle: Text(
                      'Start a DM or listening group',
                      style: type.caption,
                    ),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      unawaited(context.push('/contacts'));
                    },
                  ),
                  const SizedBox(height: 8),
                  Text('Registered Listeners', style: type.caption),
                  const SizedBox(height: 8),
                  if (people.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'No other listeners registered in backend yet. Share your Sound Sigil or invite a friend.',
                        style: type.caption.copyWith(color: colors.muted),
                      ),
                    )
                  else
                    for (final f in people.take(5))
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: 50,
                        leading: VoxAvatar(
                          name: f.name,
                          color: f.crew.color,
                          size: 38,
                          online: true,
                        ),
                        title: Text(f.name, style: type.bodyStrong),
                        subtitle: Text('@${f.username}', style: type.caption),
                        onTap: () {
                          final thread = chatsController.openOrCreateDmThread(
                            f,
                          );
                          Navigator.of(sheetContext).pop();
                          unawaited(context.push('/chats/thread/${thread.id}'));
                        },
                      ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final chatsState = ref.watch(chatsControllerProvider);
    final controller = ref.read(chatsControllerProvider.notifier);
    final profile = ref.watch(userProfileControllerProvider);

    final selecting = chatsState.selectedThreadIds.isNotEmpty;
    final visibleThreads = chatsState.threads.where((thread) {
      if (chatsState.viewingArchived != thread.archived) return false;
      if (!chatsState.viewingArchived) {
        switch (chatsState.filter) {
          case ChatsFilter.all:
            break;
          case ChatsFilter.unread:
            if (thread.unreadCount == 0) return false;
          case ChatsFilter.favorites:
            if (!thread.favorite) return false;
          case ChatsFilter.groups:
            if (thread.kind != ChatKind.group) return false;
        }
      }
      if (_query.trim().isNotEmpty) {
        final term = _query.trim().toLowerCase();
        return thread.title.toLowerCase().contains(term) ||
            thread.previewText.toLowerCase().contains(term);
      }
      return true;
    }).toList()..sort((a, b) => (b.pinned ? 1 : 0).compareTo(a.pinned ? 1 : 0));

    final archivedCount = chatsState.threads
        .where((thread) => thread.archived)
        .length;
    final unreadThreadsCount = chatsState.threads
        .where((thread) => !thread.archived && thread.unreadCount > 0)
        .length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: selecting
          ? AppBar(
              backgroundColor: colors.surface.withValues(alpha: 0.72),
              leading: IconButton(
                tooltip: 'Cancel selection',
                onPressed: controller.clearSelection,
                icon: const Icon(Icons.close),
              ),
              title: Text(
                '${chatsState.selectedThreadIds.length} selected',
                style: type.title,
              ),
              actions: [
                IconButton(
                  tooltip: 'Pin selected',
                  onPressed: () =>
                      controller.togglePinThreads(chatsState.selectedThreadIds),
                  icon: const Icon(Icons.push_pin_outlined),
                ),
                IconButton(
                  tooltip: 'Mute selected',
                  onPressed: () => controller.toggleMuteThreads(
                    chatsState.selectedThreadIds,
                  ),
                  icon: const Icon(Icons.notifications_off_outlined),
                ),
                IconButton(
                  tooltip: 'Archive selected',
                  onPressed: () => controller.toggleArchiveThreads(
                    chatsState.selectedThreadIds,
                  ),
                  icon: const Icon(Icons.archive_outlined),
                ),
              ],
            )
          : AppBar(
              backgroundColor: Colors.transparent,
              leading: chatsState.viewingArchived
                  ? IconButton(
                      tooltip: 'Back to chats',
                      onPressed: () => controller.setViewingArchived(false),
                      icon: const Icon(Icons.chevron_left),
                    )
                  : null,
              title: Text(
                chatsState.viewingArchived ? 'Archived' : 'Chats',
                style: type.title.copyWith(fontSize: 28),
              ),
              actions: [
                IconButton(
                  tooltip: 'Add friend',
                  onPressed: () => unawaited(context.push('/add-friend')),
                  icon: const Icon(Icons.qr_code_scanner),
                ),
                IconButton(
                  tooltip: 'Search chats',
                  onPressed: () {
                    setState(() {
                      _searching = !_searching;
                      if (!_searching) _query = '';
                    });
                  },
                  icon: const Icon(Icons.search),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More chat options',
                  onSelected: (value) {
                    if (value == 'archived') {
                      controller.setViewingArchived(true);
                    } else if (value == 'contacts') {
                      unawaited(context.push('/contacts'));
                    } else if (value == 'privacy') {
                      unawaited(context.push('/settings'));
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'archived',
                      child: Text('Archived chats'),
                    ),
                    PopupMenuItem(
                      value: 'contacts',
                      child: Text('Contacts and requests'),
                    ),
                    PopupMenuItem(
                      value: 'privacy',
                      child: Text('Privacy settings'),
                    ),
                  ],
                ),
                PressSquish(
                  onTap: () => unawaited(showProfileSheet(context)),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 12, left: 4),
                    child: VoxAvatar(
                      name: profile.displayName,
                      color: profile.crew.color,
                      size: 34,
                    ),
                  ),
                ),
              ],
            ),
      floatingActionButton: chatsState.viewingArchived
          ? null
          : Semantics(
              button: true,
              label: 'New chat',
              child: PressSquish(
                onTap: _showNewChatSheet,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: VoxPalette.auroraCyanStops,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: VoxPalette.violet.withValues(alpha: 0.42),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.add_comment_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.only(top: 4),
        children: [
          if (_searching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: VoxGlass.pill(
                blurSigma: 14,
                darkOverlay: false,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: TextField(
                  autofocus: true,
                  onChanged: (value) => setState(() => _query = value),
                  style: type.body,
                  decoration: InputDecoration(
                    hintText: 'Search chats, friends, or songs',
                    hintStyle: type.caption,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),

          // Vibe Status horizontal strip matching React Chats
          if (!chatsState.viewingArchived && _query.isEmpty)
            SizedBox(
              height: 92,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                children: [
                  PressSquish(
                    onTap: () => context.push('/vibe-status/me'),
                    child: SizedBox(
                      width: 66,
                      child: Column(
                        children: [
                          Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: VoxPalette.auroraCyanStops,
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: colors.bg,
                                  ),
                                  child: VoxAvatar(
                                    name: profile.displayName,
                                    color: profile.crew.color,
                                    size: 48,
                                  ),
                                ),
                              ),
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: colors.ink,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: colors.bg,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.add,
                                    size: 13,
                                    color: colors.bg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'My vibe',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: type.caption.copyWith(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (final f in catalog.friends.take(6))
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: PressSquish(
                        onTap: () => context.push('/vibe-status/${f.id}'),
                        child: SizedBox(
                          width: 64,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2.5),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: VoxPalette.auroraCyanStops,
                                  ),
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: colors.bg,
                                  ),
                                  child: VoxAvatar(
                                    name: f.name,
                                    color: f.crew.color,
                                    size: 48,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                f.name.split(' ').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: type.caption.copyWith(
                                  fontSize: 11.5,
                                  color: colors.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

          if (!chatsState.viewingArchived)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: VoxPills<ChatsFilter>(
                items: ChatsFilter.values,
                value: chatsState.filter,
                labelOf: (f) => f.label,
                badgeOf: (f) =>
                    f == ChatsFilter.unread && unreadThreadsCount > 0
                    ? '$unreadThreadsCount'
                    : null,
                onChanged: controller.setFilter,
              ),
            ),

          if (!chatsState.viewingArchived &&
              chatsState.filter == ChatsFilter.all &&
              _query.isEmpty) ...[
            if (archivedCount > 0)
              InkWell(
                onTap: () => controller.setViewingArchived(true),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.archive_outlined,
                        color: colors.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 16),
                      Expanded(child: Text('Archived', style: type.bodyStrong)),
                      Text('$archivedCount', style: type.caption),
                    ],
                  ),
                ),
              ),
            InkWell(
              onTap: () => ref
                  .read(playerControllerProvider.notifier)
                  .notify('Locked chats unlock with device biometrics'),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, color: colors.muted, size: 20),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text('Locked chats', style: type.bodyStrong),
                    ),
                    Text('1', style: type.caption),
                  ],
                ),
              ),
            ),
          ],

          if (visibleThreads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.line),
                ),
                child: Column(
                  children: [
                    Text('No conversations here', style: type.title),
                    const SizedBox(height: 6),
                    Text(
                      'Start a chat with a friend to send songs and pin Echoes.',
                      textAlign: TextAlign.center,
                      style: type.body.copyWith(color: colors.muted),
                    ),
                    const SizedBox(height: 16),
                    VoxGlassButton(
                      label: 'Find friends',
                      onPressed: () => unawaited(context.push('/contacts')),
                    ),
                  ],
                ),
              ),
            )
          else
            for (var i = 0; i < visibleThreads.length; i++)
              Builder(
                builder: (context) {
                  final thread = visibleThreads[i];
                  final selected = chatsState.selectedThreadIds.contains(
                    thread.id,
                  );
                  final friend = thread.friendId != null
                      ? catalog.friendById(thread.friendId!)
                      : null;
                  final listeningTitle = friend?.listeningSongId != null
                      ? catalog.songById(friend!.listeningSongId!).title
                      : null;

                  return VoxStagger(
                    index: i,
                    child: Dismissible(
                      key: ValueKey('thread_${thread.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: VoxPalette.violet.withValues(alpha: 0.25),
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: Text(
                          thread.archived ? 'Unarchive' : 'Archive',
                          style: type.bodyStrong,
                        ),
                      ),
                      onDismissed: (_) =>
                          controller.toggleArchiveThreads({thread.id}),
                      child: InkWell(
                        onLongPress: () => controller.toggleSelected(thread.id),
                        onTap: () {
                          if (selecting) {
                            controller.toggleSelected(thread.id);
                            return;
                          }
                          controller.markRead(thread.id);
                          unawaited(context.push('/chats/thread/${thread.id}'));
                        },
                        child: Container(
                          color: selected
                              ? VoxPalette.violet.withValues(alpha: 0.18)
                              : Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              if (thread.kind == ChatKind.group)
                                Container(
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        thread.crew.color,
                                        Color.lerp(
                                          thread.crew.color,
                                          Colors.white,
                                          0.4,
                                        )!,
                                      ],
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.groups_outlined,
                                    color: Color(0xFF0B0B12),
                                    size: 24,
                                  ),
                                )
                              else
                                VoxAvatar(
                                  name: thread.title,
                                  color: thread.crew.color,
                                  size: 52,
                                  online: friend?.online,
                                ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            thread.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: type.bodyStrong.copyWith(
                                              fontSize: 16,
                                            ),
                                          ),
                                        ),
                                        if (thread.isLive) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: VoxPalette.magenta
                                                  .withValues(alpha: 0.20),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'LIVE',
                                              style: type.caption.copyWith(
                                                color: VoxPalette.magenta,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                        ],
                                        const SizedBox(width: 8),
                                        Text(
                                          thread.timeLabel,
                                          style: type.caption.copyWith(
                                            fontSize: 12,
                                            color: thread.unreadCount > 0
                                                ? colors.link
                                                : colors.faint,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (listeningTitle != null) ...[
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          VoxEqualizer(
                                            bars: 3,
                                            height: 11,
                                            color: colors.cyan,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              listeningTitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: type.caption.copyWith(
                                                fontSize: 12.5,
                                                color: colors.cyan,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        if (thread.lastTick != null) ...[
                                          EchoTicks(
                                            state: thread.lastTick!,
                                            idleColor: colors.muted,
                                            readColor: VoxPalette.cyan,
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Text(
                                            thread.isTyping
                                                ? 'typing...'
                                                : thread.previewText,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: type.body.copyWith(
                                              fontSize: 14,
                                              color: thread.isTyping
                                                  ? colors.link
                                                  : colors.muted,
                                            ),
                                          ),
                                        ),
                                        if (thread.pinned)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Icon(
                                              Icons.push_pin_outlined,
                                              size: 14,
                                              color: colors.faint,
                                            ),
                                          ),
                                        if (thread.muted)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Icon(
                                              Icons.notifications_off_outlined,
                                              size: 15,
                                              color: colors.faint,
                                            ),
                                          ),
                                        if (thread.unreadCount > 0)
                                          Container(
                                            margin: const EdgeInsets.only(
                                              left: 8,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 7,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: thread.muted
                                                  ? null
                                                  : const LinearGradient(
                                                      colors: VoxPalette
                                                          .auroraCyanStops,
                                                    ),
                                              color: thread.muted
                                                  ? colors.faint.withValues(
                                                      alpha: 0.4,
                                                    )
                                                  : null,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              '${thread.unreadCount}',
                                              style: type.caption.copyWith(
                                                fontSize: 11,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          if (!chatsState.viewingArchived)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline, size: 14, color: colors.muted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Private chats, protected in transit and at rest.',
                      textAlign: TextAlign.center,
                      style: type.caption,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
