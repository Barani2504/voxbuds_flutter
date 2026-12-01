import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/core/theme/vox_widgets.dart';
import 'package:voxbuds/features/profile/presentation/profile_sheet.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Chats hub restyled to Midnight Violet Glass: frosted filter pills, glowing
/// Aurora `New chat` pill button, crew gradient avatars, cyan `Live` dot & read
/// ticks, and translucent glass conversation rows.
class ChatsScreen extends ConsumerStatefulWidget {
  /// Creates a [ChatsScreen].
  const new({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  bool _searching = false;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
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
                style: type.display,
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
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: profile.crew.gradient,
                      ),
                      child: PresenceOrb(
                        name: profile.displayName,
                        crewColor: profile.crew.color,
                        labelColor: profile.crew.contrastLabel,
                        glyph: profile.crew.glyph,
                        size: 32,
                        liveAmbientEnabled: false,
                      ),
                    ),
                  ),
                ),
              ],
            ),
      floatingActionButton: chatsState.viewingArchived
          ? null
          : VoxAuroraButton(
              label: 'New chat',
              icon: Icons.edit_outlined,
              onPressed: () => unawaited(context.push('/contacts')),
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
          if (!chatsState.viewingArchived)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  for (final filter in ChatsFilter.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PressSquish(
                        onTap: () => controller.setFilter(filter),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            gradient: chatsState.filter == filter
                                ? colors.auroraButtonGradient
                                : null,
                            color: chatsState.filter == filter
                                ? null
                                : colors.glassFill,
                            border: Border.all(
                              color: chatsState.filter == filter
                                  ? Colors.transparent
                                  : colors.line,
                            ),
                            boxShadow: chatsState.filter == filter
                                ? [
                                    BoxShadow(
                                      color: VoxPalette.violet.withValues(
                                        alpha: 0.32,
                                      ),
                                      blurRadius: 12,
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            filter == ChatsFilter.unread &&
                                    unreadThreadsCount > 0
                                ? '${filter.label} ($unreadThreadsCount)'
                                : filter.label,
                            style: type.caption.copyWith(
                              color: chatsState.filter == filter
                                  ? Colors.white
                                  : colors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!chatsState.viewingArchived &&
              chatsState.filter == ChatsFilter.all &&
              _query.isEmpty &&
              archivedCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: PressSquish(
                onTap: () => controller.setViewingArchived(true),
                child: VoxGlass.readable(
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.archive_outlined, color: colors.link),
                      const SizedBox(width: 14),
                      Expanded(child: Text('Archived', style: type.bodyStrong)),
                      Text('$archivedCount', style: type.caption),
                    ],
                  ),
                ),
              ),
            ),
          if (visibleThreads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: VoxGlass.readable(
                padding: const EdgeInsets.all(24),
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
            for (final thread in visibleThreads)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Dismissible(
                  key: ValueKey('thread_${thread.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    decoration: BoxDecoration(
                      color: VoxPalette.violet.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    child: Text(
                      thread.archived ? 'Unarchive' : 'Archive',
                      style: type.bodyStrong,
                    ),
                  ),
                  onDismissed: (_) =>
                      controller.toggleArchiveThreads({thread.id}),
                  child: PressSquish(
                    scaleDown: 0.985,
                    onLongPress: () => controller.toggleSelected(thread.id),
                    onTap: () {
                      if (selecting) {
                        controller.toggleSelected(thread.id);
                        return;
                      }
                      controller.markRead(thread.id);
                      unawaited(context.push('/chats/thread/${thread.id}'));
                    },
                    child: VoxGlass.readable(
                      borderRadius: 20,
                      scrimOpacity:
                          chatsState.selectedThreadIds.contains(thread.id)
                          ? 0.85
                          : 0.72,
                      tintColor:
                          chatsState.selectedThreadIds.contains(thread.id)
                          ? VoxPalette.violet.withValues(alpha: 0.22)
                          : null,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: thread.crew.gradient,
                            ),
                            child: PresenceOrb(
                              name: thread.title,
                              crewColor: thread.crew.color,
                              labelColor: thread.crew.contrastLabel,
                              glyph: thread.crew.glyph,
                              size: 46,
                              liveAmbientEnabled: false,
                            ),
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
                                        style: type.bodyStrong,
                                      ),
                                    ),
                                    if (thread.isLive) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: VoxPalette.cyan.withValues(
                                            alpha: 0.16,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: VoxPalette.cyan.withValues(
                                              alpha: 0.45,
                                            ),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              width: 5,
                                              height: 5,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: VoxPalette.cyan,
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Live',
                                              style: type.caption.copyWith(
                                                color: colors.cyan,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(width: 8),
                                    Text(thread.timeLabel, style: type.caption),
                                  ],
                                ),
                                const SizedBox(height: 4),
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
                                            ? 'Typing...'
                                            : thread.previewText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: type.body.copyWith(
                                          color: thread.isTyping
                                              ? colors.link
                                              : colors.muted,
                                        ),
                                      ),
                                    ),
                                    if (thread.muted)
                                      Padding(
                                        padding: const EdgeInsets.only(left: 6),
                                        child: Icon(
                                          Icons.notifications_off_outlined,
                                          size: 16,
                                          color: colors.muted,
                                        ),
                                      ),
                                    if (thread.unreadCount > 0)
                                      Container(
                                        margin: const EdgeInsets.only(left: 8),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: colors.auroraButtonGradient,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: Text(
                                          '${thread.unreadCount}',
                                          style: type.caption.copyWith(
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
              ),
          if (!chatsState.viewingArchived)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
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
