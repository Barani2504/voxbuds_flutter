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
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/player/presentation/widgets/scrub_wave.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// DM or group thread screen aligned to React `Conversation` (`gAsiyN6VGcsrraDH9i85Ld.frame`):
/// Clean frosted header with Listen Together (`Headphones`) + Voice Call icons,
/// floating Now Playing capsule (`Join`), pinned message banner, solid violet
/// outgoing / raised incoming bubbles (`18`/`6` tail), overlapping reaction chips,
/// rich Song cards (`Queue / Playlist / Together` + `PortalPlayer`), `EqTyping`,
/// `Drop what's playing` bar above the composer, and zero missing-glyph boxes.
class ConversationScreen extends ConsumerStatefulWidget {
  /// Creates a [ConversationScreen].
  const new({required this.chatId, super.key});

  /// Active thread id.
  final String chatId;

  @override
  ConsumerState<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends ConsumerState<ConversationScreen> {
  final TextEditingController _textController = TextEditingController();
  final GlobalKey _composerDropKey = GlobalKey();
  String? _playingVoiceId;
  ChatMessage? _replyTo;
  bool _searching = false;
  String _searchQuery = '';
  String _wallpaper = 'Orbit';

  @override
  void initState() {
    super.initState();
    final draft = ref.read(chatsControllerProvider).drafts[widget.chatId] ?? '';
    _textController.text = draft;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _sendText() {
    final body = _textController.text.trim();
    if (body.isEmpty) return;
    ref
        .read(chatsControllerProvider.notifier)
        .sendMessage(
          chatId: widget.chatId,
          type: ChatMessageType.text,
          text: body,
          replyToId: _replyTo?.id,
        );
    _textController.clear();
    ref.read(chatsControllerProvider.notifier).setDraft(widget.chatId, '');
    setState(() => _replyTo = null);
  }

  void _dropCurrentSong() {
    final currentSong = ref.read(playerControllerProvider).currentSong;
    if (currentSong == null) {
      ref
          .read(playerControllerProvider.notifier)
          .notify('Play a song first to drop it in chat.');
      return;
    }
    final currentSec = ref.read(playerControllerProvider).position.inSeconds;
    final bus = ref.read(dropBusProvider);
    final senderCrew = ref.read(userProfileControllerProvider).crew;

    bus.launch(
      DropRequest(
        fromKey: bus.orbKey,
        toKey: _composerDropKey,
        color: senderCrew.color,
        fromOrb: true,
        onLand: () {
          if (!mounted) return;
          ref
              .read(chatsControllerProvider.notifier)
              .sendMessage(
                chatId: widget.chatId,
                type: ChatMessageType.song,
                songId: currentSong.id,
                text: currentSong.title,
                echoAtSeconds: currentSec,
                echoEmoji: '🔥',
              );
          ref
              .read(playerControllerProvider.notifier)
              .notify('Sent "${currentSong.title}"');
        },
      ),
    );
  }

  Future<void> _showWallpaperSheet() async {
    final type = context.voxType;
    final colors = context.voxColors;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return VoxGlass.surface(
          borderRadius: 28,
          scrimOpacity: 0.90,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Chat wallpaper', style: type.title),
                  const SizedBox(height: 14),
                  GridView.count(
                    shrinkWrap: true,
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.85,
                    children: [
                      for (final preset in const [
                        'Orbit',
                        'Plain',
                        'Dusk',
                        'Tide',
                        'Ink',
                        'Static',
                      ])
                        PressSquish(
                          onTap: () {
                            setState(() => _wallpaper = preset);
                            Navigator.of(sheetContext).pop();
                          },
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _ChatWallpaperLayer(
                                  wallpaper: preset,
                                  colors: colors,
                                  child: const SizedBox.expand(),
                                ),
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: _wallpaper == preset
                                          ? colors.cyan
                                          : colors.line,
                                      width: _wallpaper == preset ? 2 : 1,
                                    ),
                                  ),
                                  padding: const EdgeInsets.all(8),
                                  alignment: Alignment.bottomLeft,
                                  child: Text(
                                    preset,
                                    style: type.caption.copyWith(
                                      color: colors.ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showDisappearingSheet(ChatThread thread) async {
    final colors = context.voxColors;
    final type = context.voxType;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.raised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Text('Disappearing messages', style: type.title),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'New messages expire automatically according to the thread TTL policy.',
                  style: type.caption,
                ),
              ),
              const SizedBox(height: 8),
              for (final policy in DisappearingPolicy.values)
                ListTile(
                  title: Text(policy.label, style: type.body),
                  trailing: thread.disappearing == policy
                      ? Icon(Icons.check, color: colors.brand)
                      : null,
                  onTap: () {
                    ref
                        .read(chatsControllerProvider.notifier)
                        .setDisappearingPolicy(thread.id, policy);
                    Navigator.of(sheetContext).pop();
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showReportDialog(String targetLabel) async {
    final colors = context.voxColors;
    final type = context.voxType;
    var reason = 'Unwanted spam';

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              backgroundColor: colors.raised,
              title: Text('Report $targetLabel', style: type.title),
              content: RadioGroup<String>(
                groupValue: reason,
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => reason = value);
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final option in const [
                      'Unwanted spam',
                      'Harassment or abuse',
                      'Inappropriate audio or note',
                    ])
                      RadioListTile<String>(
                        value: option,
                        title: Text(option, style: type.body),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    ref
                        .read(chatsControllerProvider.notifier)
                        .submitReport(targetLabel, reason);
                    Navigator.of(dialogContext).pop();
                    ref
                        .read(playerControllerProvider.notifier)
                        .notify('Report submitted for moderation review');
                  },
                  child: const Text('Submit report'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showMessageActions(ChatMessage message) async {
    final colors = context.voxColors;
    final type = context.voxType;
    final controller = ref.read(chatsControllerProvider.notifier);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.raised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final emoji in const ['🔥', '💜', '😭', '🪩', '✨'])
                      ActionChip(
                        label: Semantics(
                          label: emoji,
                          child: _conversationReactionIcon(emoji, size: 18),
                        ),
                        onPressed: () {
                          controller.toggleReaction(
                            widget.chatId,
                            message.id,
                            emoji,
                          );
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.reply),
                title: Text('Reply', style: type.body),
                onTap: () {
                  setState(() => _replyTo = message);
                  Navigator.of(sheetContext).pop();
                },
              ),
              ListTile(
                leading: Icon(message.starred ? Icons.star : Icons.star_border),
                title: Text(
                  message.starred ? 'Remove star' : 'Star message',
                  style: type.body,
                ),
                onTap: () {
                  controller.toggleStar(widget.chatId, message.id);
                  Navigator.of(sheetContext).pop();
                },
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: Text('Report message', style: type.body),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  unawaited(_showReportDialog('message'));
                },
              ),
              const SizedBox(height: 8),
            ],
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
    final chatsController = ref.read(chatsControllerProvider.notifier);
    final playerState = ref.watch(playerControllerProvider);
    final playerController = ref.read(playerControllerProvider.notifier);

    final thread = chatsState.threads.firstWhere(
      (t) => t.id == widget.chatId,
      orElse: () => chatsState.threads.first,
    );
    final messages = chatsState.messagesByChat[thread.id] ?? const [];
    final isGroup = thread.kind == ChatKind.group;
    final friend = thread.friendId != null
        ? catalog.friendById(thread.friendId!)
        : null;
    final friendListening = friend?.listeningSongId != null
        ? catalog.songById(friend!.listeningSongId!)
        : null;

    final statusLine = isGroup
        ? '${thread.memberIds.length} members · 4 online'
        : friendListening != null
        ? 'listening to ${friendListening.title}'
        : 'Online';

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.surface.withValues(alpha: 0.88),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.chevron_left, size: 28),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            VoxAvatar(
              name: thread.title,
              color: thread.crew.color,
              size: 38,
              online: friend?.online,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.bodyStrong,
                  ),
                  Text(
                    statusLine,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: type.caption.copyWith(
                      fontSize: 12,
                      color: statusLine.startsWith('listening')
                          ? colors.cyan
                          : colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Listen together',
            onPressed: () => context.push('/vox-room'),
            icon: Icon(Icons.headphones_outlined, color: colors.ink, size: 21),
          ),
          IconButton(
            tooltip: 'Search messages',
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _searchQuery = '';
            }),
            icon: Icon(Icons.search, color: colors.ink, size: 21),
          ),
          PopupMenuButton<String>(
            tooltip: 'Conversation options',
            onSelected: (value) {
              if (value == 'wallpaper') {
                unawaited(_showWallpaperSheet());
              } else if (value == 'disappearing') {
                unawaited(_showDisappearingSheet(thread));
              } else if (value == 'mute') {
                chatsController.toggleMuteThreads({thread.id});
              } else if (value == 'report') {
                unawaited(_showReportDialog(thread.title));
              } else if (value == 'block' && friend != null) {
                chatsController.blockUser(
                  FriendRequestItem(
                    id: friend.id,
                    name: friend.name,
                    username: friend.username,
                    crew: friend.crew,
                    mutualFriends: 1,
                    matchPercent: friend.matchPercent,
                  ),
                );
                context.pop();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'wallpaper',
                child: Text('Wallpaper ($_wallpaper)'),
              ),
              PopupMenuItem(
                value: 'disappearing',
                child: Text(
                  'Disappearing messages (${thread.disappearing.label})',
                ),
              ),
              PopupMenuItem(
                value: 'mute',
                child: Text(
                  thread.muted ? 'Unmute notifications' : 'Mute notifications',
                ),
              ),
              const PopupMenuItem(
                value: 'report',
                child: Text('Report conversation'),
              ),
              if (friend != null)
                PopupMenuItem(
                  value: 'block',
                  child: Text('Block ${friend.name}'),
                ),
            ],
          ),
        ],
      ),
      body: _ChatWallpaperLayer(
        wallpaper: _wallpaper,
        colors: colors,
        child: VoxCenteredStage(
          maxWidth: 740,
          child: Column(
            children: [
              // Floating Now Playing capsule matching React Conversation
              if (friendListening != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
                  child: PressSquish(
                    onTap: () =>
                        unawaited(playerController.playSong(friendListening)),
                    child: VoxGlass.pill(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SonicFingerprintArt(
                            seedId: friendListening.albumId,
                            size: 24,
                            radius: 99,
                          ),
                          const SizedBox(width: 8),
                          VoxEqualizer(bars: 3, height: 11, color: colors.cyan),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              '${friend!.name.split(' ').first} · ${friendListening.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.caption.copyWith(color: colors.ink),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Join',
                            style: type.caption.copyWith(
                              color: colors.cyan,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (_searching)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: VoxGlass.pill(
                    blurSigma: 14,
                    darkOverlay: false,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: TextField(
                      autofocus: true,
                      onChanged: (value) =>
                          setState(() => _searchQuery = value),
                      style: type.body,
                      decoration: InputDecoration(
                        hintText: 'Find in conversation',
                        hintStyle: type.caption,
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              if (thread.disappearing != DisappearingPolicy.off)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  color: colors.surface,
                  child: Text(
                    'Disappearing messages active · ${thread.disappearing.label}',
                    textAlign: TextAlign.center,
                    style: type.caption,
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                  itemCount: messages.length + (thread.isTyping ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == messages.length) {
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colors.raised,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              EqTyping(color: colors.cyan, bpm: 118),
                              const SizedBox(width: 8),
                              Text(
                                'typing',
                                style: type.caption.copyWith(
                                  color: colors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final message = messages[index];
                    final matchesQuery =
                        _searchQuery.trim().isNotEmpty &&
                        (message.text?.toLowerCase().contains(
                              _searchQuery.trim().toLowerCase(),
                            ) ??
                            false);

                    return _ChatBubbleRow(
                      chatId: thread.id,
                      message: message,
                      isGroup: isGroup,
                      highlighted: matchesQuery,
                      playingVoice: _playingVoiceId == message.id,
                      onToggleVoice: () {
                        setState(() {
                          _playingVoiceId = _playingVoiceId == message.id
                              ? null
                              : message.id;
                        });
                      },
                      onReplySwipe: () => setState(() => _replyTo = message),
                      onLongPress: () =>
                          unawaited(_showMessageActions(message)),
                      onVotePoll: (optionIndex) => chatsController.votePoll(
                        thread.id,
                        message.id,
                        optionIndex,
                      ),
                      onOpenViewOnce: () =>
                          chatsController.openViewOnce(thread.id, message.id),
                    );
                  },
                ),
              ),
              if (_replyTo != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    border: Border(top: BorderSide(color: colors.line)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.reply, size: 18, color: colors.link),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _replyTo!.text ?? 'Replying to message',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.caption,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel reply',
                        onPressed: () => setState(() => _replyTo = null),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                ),

              // Drop what's playing pill above composer matching React
              if (playerState.currentSong != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: PressSquish(
                    onTap: _dropCurrentSong,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SonicFingerprintArt(
                            seedId: playerState.currentSong!.albumId,
                            imageUrl:
                                playerState.currentSong!.effectiveThumbnailUrl,
                            size: 20,
                            radius: 99,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Drop what’s playing · ',
                            style: type.caption.copyWith(
                              color: colors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              playerState.currentSong!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: type.caption.copyWith(color: colors.muted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Frosted Composer bar
              VoxGlass.surface(
                key: _composerDropKey,
                borderRadius: 0,
                scrimOpacity: 0.90,
                showBorder: false,
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Send song',
                        constraints: const BoxConstraints(
                          minWidth: 42,
                          minHeight: 42,
                        ),
                        onPressed: _dropCurrentSong,
                        icon: Icon(Icons.music_note, color: colors.link),
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: colors.raised,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: colors.line),
                          ),
                          child: TextField(
                            controller: _textController,
                            onChanged: (value) =>
                                chatsController.setDraft(widget.chatId, value),
                            onSubmitted: (_) => _sendText(),
                            style: type.body,
                            decoration: InputDecoration(
                              hintText: 'Message',
                              hintStyle: type.caption,
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 11,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Send voice clip',
                        constraints: const BoxConstraints(
                          minWidth: 42,
                          minHeight: 42,
                        ),
                        onPressed: () {
                          chatsController.sendMessage(
                            chatId: widget.chatId,
                            type: ChatMessageType.voice,
                            voiceDurationSeconds: 8,
                            transcript: 'Quick studio clip',
                          );
                        },
                        icon: Icon(Icons.mic_none, color: colors.ink),
                      ),
                      PressSquish(
                        onTap: _sendText,
                        enableHaptic: true,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: colors.auroraButtonGradient,
                          ),
                          child: const Icon(
                            Icons.send,
                            color: Colors.white,
                            size: 19,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatBubbleRow extends ConsumerWidget {
  const new({
    required this.chatId,
    required this.message,
    required this.isGroup,
    required this.highlighted,
    required this.playingVoice,
    required this.onToggleVoice,
    required this.onReplySwipe,
    required this.onLongPress,
    required this.onVotePoll,
    required this.onOpenViewOnce,
  });

  final String chatId;
  final ChatMessage message;
  final bool isGroup;
  final bool highlighted;
  final bool playingVoice;
  final VoidCallback onToggleVoice;
  final VoidCallback onReplySwipe;
  final VoidCallback onLongPress;
  final ValueChanged<int> onVotePoll;
  final VoidCallback onOpenViewOnce;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final catalog = ref.watch(catalogRepositoryProvider);
    final playerController = ref.read(playerControllerProvider.notifier);

    final myProfile = ref.watch(userProfileControllerProvider);
    final isMine =
        message.senderId == 'me' ||
        (myProfile.id.isNotEmpty && message.senderId == myProfile.id);
    final sender = isMine ? null : catalog.friendById(message.senderId);
    final senderCrew = isMine
        ? myProfile.crew
        : CrewIdentity.forUserId(message.senderId);
    final textColor = isMine ? Colors.white : colors.ink;
    final mutedTextColor = isMine
        ? Colors.white.withValues(alpha: 0.78)
        : colors.muted;
    final portalKey = GlobalKey();
    final echoCardKey = GlobalKey();
    final hasReactions = message.reactions.isNotEmpty;
    final isSongBubble =
        message.type == ChatMessageType.song && message.songId != null;
    final songCardAlbum = isSongBubble
        ? catalog.albumById(catalog.songById(message.songId!).albumId)
        : null;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        onHorizontalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) > 250) {
            onReplySwipe();
          }
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 300),
              margin: EdgeInsets.only(bottom: hasReactions ? 18 : 8),
              padding: isSongBubble
                  ? const EdgeInsets.fromLTRB(8, 8, 8, 8)
                  : const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                // React Conversation uses translucent dark glass for song cards,
                // solid violet for outgoing text, raised surface for incoming.
                color: isSongBubble
                    ? (isMine
                          ? Color.alphaBlend(
                              VoxPalette.violet.withValues(alpha: 0.24),
                              colors.surface,
                            )
                          : colors.raised)
                    : (isMine ? VoxPalette.violet : colors.raised),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMine ? 18 : 6),
                  bottomRight: Radius.circular(isMine ? 6 : 18),
                ),
                border: highlighted
                    ? Border.all(color: colors.cyan, width: 1.8)
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isGroup && !isMine && sender != null) ...[
                    Text(
                      sender.name,
                      style: type.caption.copyWith(
                        color: senderCrew.color,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (message.replyToId != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          left: BorderSide(color: senderCrew.color, width: 3),
                        ),
                      ),
                      child: Text(
                        'Replying to thread',
                        style: type.caption.copyWith(color: mutedTextColor),
                      ),
                    ),
                  if (message.type == ChatMessageType.song &&
                      message.songId != null) ...[
                    _SongMessageCard(
                      song: catalog.songById(message.songId!),
                      artistName: catalog
                          .artistById(
                            catalog.songById(message.songId!).artistId,
                          )
                          .name,
                      albumShapeIndex: songCardAlbum?.shapeIndex,
                      albumPalette: songCardAlbum?.crewColors
                          .map((c) => c.color)
                          .toList(),
                      crew: senderCrew,
                      portalKey: portalKey,
                      echoCardKey: echoCardKey,
                      echoAtSeconds: message.echoAtSeconds,
                      onQueue: () => playerController.addToQueue(
                        catalog.songById(message.songId!),
                      ),
                      onTogether: () => context.push('/vox-room'),
                      onOpenPortal: () {
                        final song = catalog.songById(message.songId!);
                        unawaited(playerController.playSong(song));
                        showContextPortal(
                          context: context,
                          sourceKey: portalKey,
                          builder: (close) => _PortalPlayerBody(
                            song: song,
                            artistName: catalog.artistById(song.artistId).name,
                            onClose: close,
                          ),
                        );
                      },
                      onShareEchoCard: () {
                        unawaited(
                          ShareCardExporter.exportAndShare(
                            boundaryKey: echoCardKey,
                            fileName: 'voxbuds_echo_${message.songId}',
                            shareText:
                                'Echo on ${catalog.songById(message.songId!).title}',
                            deepLink: 'https://voxbuds.app/s/${message.songId}',
                          ),
                        );
                      },
                    ),
                    if (message.text != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        message.text!,
                        style: type.body.copyWith(color: textColor),
                      ),
                    ],
                  ] else if (message.type == ChatMessageType.voice) ...[
                    Row(
                      children: [
                        IconButton(
                          tooltip: playingVoice ? 'Pause voice' : 'Play voice',
                          onPressed: onToggleVoice,
                          icon: Icon(
                            playingVoice ? Icons.pause : Icons.play_arrow,
                            color: textColor,
                          ),
                        ),
                        Expanded(
                          child: SingingWave(
                            activeColor: senderCrew.color,
                            inactiveColor: mutedTextColor,
                            playing: playingVoice,
                            progress: playingVoice ? 0.55 : 0.25,
                            seed: message.id.hashCode,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatTrackSeconds(message.voiceDurationSeconds ?? 8),
                          style: type.caption.copyWith(color: mutedTextColor),
                        ),
                      ],
                    ),
                    if (message.transcript != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          message.transcript!,
                          style: type.caption.copyWith(color: mutedTextColor),
                        ),
                      ),
                  ] else if (message.type == ChatMessageType.viewOnce) ...[
                    InkWell(
                      onTap: message.viewOnceOpened ? null : onOpenViewOnce,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: colors.cyan,
                                    width: 1.5,
                                  ),
                                ),
                                child: Icon(
                                  message.viewOnceOpened
                                      ? Icons.visibility_off_outlined
                                      : Icons.local_fire_department_outlined,
                                  size: 15,
                                  color: colors.cyan,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  message.viewOnceOpened
                                      ? 'Opened view-once clip'
                                      : (message.text ?? 'Photo · view once'),
                                  style: type.bodyStrong.copyWith(
                                    color: textColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Best-effort view-once, screenshots are not blocked.',
                            style: type.caption.copyWith(color: mutedTextColor),
                          ),
                        ],
                      ),
                    ),
                  ] else if (message.type == ChatMessageType.poll) ...[
                    Text(
                      message.pollQuestion ?? 'Poll',
                      style: type.bodyStrong.copyWith(color: textColor),
                    ),
                    const SizedBox(height: 8),
                    for (var i = 0; i < message.pollOptions.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textColor,
                            side: BorderSide(color: colors.line),
                          ),
                          onPressed: () => onVotePoll(i),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  message.pollOptions[i].label,
                                  style: type.body.copyWith(color: textColor),
                                ),
                              ),
                              Text(
                                '${message.pollOptions[i].voterIds.length}',
                                style: type.caption.copyWith(
                                  color: mutedTextColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ] else if (message.type == ChatMessageType.event) ...[
                    Text(
                      message.eventTitle ?? 'Listening party',
                      style: type.bodyStrong.copyWith(color: textColor),
                    ),
                    if (message.eventWhen != null)
                      Text(
                        message.eventWhen!,
                        style: type.caption.copyWith(color: mutedTextColor),
                      ),
                    const SizedBox(height: 4),
                    Text(
                      '${message.eventGoingIds.length} going',
                      style: type.caption.copyWith(color: mutedTextColor),
                    ),
                  ] else ...[
                    Text(
                      message.text ?? '',
                      style: type.body.copyWith(color: textColor),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (message.starred)
                        Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: Icon(
                            Icons.star,
                            size: 12,
                            color: colors.sodium,
                          ),
                        ),
                      Text(
                        message.timeLabel,
                        style: type.caption.copyWith(
                          color: mutedTextColor,
                          fontSize: 11,
                        ),
                      ),
                      if (isMine && message.tick != null) ...[
                        const SizedBox(width: 6),
                        EchoTicks(
                          state: message.tick!,
                          idleColor: mutedTextColor,
                          readColor: const Color(0xFFA5F3FC),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (hasReactions)
              Positioned(
                bottom: 6,
                left: isMine ? null : 10,
                right: isMine ? 10 : null,
                child: Semantics(
                  label: message.reactions.join(' '),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: colors.line),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < message.reactions.length; i++) ...[
                          if (i > 0) const SizedBox(width: 4),
                          _conversationReactionIcon(
                            message.reactions[i],
                            size: 13,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _SongMessageCard extends StatelessWidget {
  const new({
    required this.song,
    required this.artistName,
    required this.crew,
    required this.portalKey,
    required this.echoCardKey,
    required this.onQueue,
    required this.onTogether,
    required this.onOpenPortal,
    required this.onShareEchoCard,
    this.albumShapeIndex,
    this.albumPalette,
    this.echoAtSeconds,
  });

  final Song song;
  final String artistName;
  final int? albumShapeIndex;
  final List<Color>? albumPalette;
  final CrewIdentity crew;
  final GlobalKey portalKey;
  final GlobalKey echoCardKey;
  final VoidCallback onQueue;
  final VoidCallback onTogether;
  final VoidCallback onOpenPortal;
  final VoidCallback onShareEchoCard;
  final int? echoAtSeconds;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return RepaintBoundary(
      key: echoCardKey,
      child: InkWell(
        key: portalKey,
        onTap: onOpenPortal,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SonicFingerprintArt(
                    seedId: song.albumId,
                    paletteOverride: albumPalette,
                    shapeIndex: albumShapeIndex,
                    imageUrl: song.effectiveThumbnailUrl,
                    size: 46,
                    radius: 10,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.bodyStrong.copyWith(color: colors.ink),
                        ),
                        Text(
                          artistName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: type.caption.copyWith(color: colors.muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share Echo card',
                    onPressed: onShareEchoCard,
                    icon: Icon(Icons.ios_share, size: 17, color: colors.muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow,
                      color: Color(0xFF0B0B12),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SingingWave(
                      activeColor: crew.color,
                      inactiveColor: colors.line,
                      progress: 0.35,
                      seed: song.id.hashCode,
                      height: 22,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatTrackSeconds(song.durationSeconds),
                    style: type.caption.copyWith(fontSize: 11),
                  ),
                ],
              ),
              if (echoAtSeconds != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    gradient: crew.gradient,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt, size: 13, color: crew.contrastLabel),
                      const SizedBox(width: 4),
                      Text(
                        'Echo at ${formatTrackSeconds(echoAtSeconds!)}',
                        style: type.caption.copyWith(
                          fontSize: 11.5,
                          color: crew.contrastLabel,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _CardActionChip(
                      icon: Icons.playlist_add,
                      label: 'Queue',
                      onTap: onQueue,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _CardActionChip(
                      icon: Icons.headphones_outlined,
                      label: 'Together',
                      onTap: onTogether,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardActionChip extends StatelessWidget {
  const new({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;

    return PressSquish(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: colors.raised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: colors.ink),
            const SizedBox(width: 4),
            Text(
              label,
              style: type.caption.copyWith(
                fontSize: 11.5,
                color: colors.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PortalPlayerBody extends ConsumerWidget {
  const new({
    required this.song,
    required this.artistName,
    required this.onClose,
  });

  final Song song;
  final String artistName;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.voxColors;
    final type = context.voxType;
    final state = ref.watch(playerControllerProvider);
    final controller = ref.read(playerControllerProvider.notifier);

    return Scaffold(
      backgroundColor: colors.bg,
      body: VoxMeshBackground(
        palette: const [VoxPalette.violet, VoxPalette.magenta, VoxPalette.cyan],
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: onClose,
                      icon: Icon(Icons.keyboard_arrow_down, color: colors.ink),
                    ),
                    const Spacer(),
                    Text(
                      'Swipe down to return to chat',
                      style: type.caption.copyWith(color: colors.muted),
                    ),
                    const Spacer(),
                    const SizedBox(width: 48),
                  ],
                ),
                const Spacer(),
                SonicFingerprintArt(
                  seedId: song.albumId,
                  size: 240,
                  radius: 28,
                  showShadow: true,
                ),
                const SizedBox(height: 24),
                Text(song.title, style: type.display),
                Text(
                  artistName,
                  style: type.body.copyWith(color: colors.muted),
                ),
                const SizedBox(height: 20),
                ScrubWave(
                  progress: state.progress,
                  durationSeconds: song.durationSeconds,
                  playing: state.playing,
                  seed: song.id.hashCode,
                  echoes: state.visibleEchoes,
                  onSeek: (p) => unawaited(controller.seekProgress(p)),
                  onScrubChanged: controller.setScrubbing,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    VoxGlassButton(
                      label: 'Add to queue',
                      onPressed: () => controller.addToQueue(song),
                    ),
                    const SizedBox(width: 14),
                    PressSquish(
                      onTap: () => unawaited(controller.togglePlay()),
                      child: Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: colors.ink,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          state.playing ? Icons.pause : Icons.play_arrow,
                          color: colors.bg,
                          size: 30,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatWallpaperLayer extends StatelessWidget {
  const new({
    required this.wallpaper,
    required this.colors,
    required this.child,
  });

  final String wallpaper;
  final VoxColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (wallpaper == 'Static') {
      return CustomPaint(
        painter: _StaticWallpaperPainter(bg: colors.bg, stripe: colors.surface),
        child: child,
      );
    }

    Alignment center;
    Color accent;
    double alpha;
    var base = colors.bg;

    switch (wallpaper) {
      case 'Dusk':
        center = Alignment.bottomLeft;
        accent = VoxPalette.magenta;
        alpha = 0.14;
      case 'Tide':
        center = Alignment.topCenter;
        accent = VoxPalette.cyan;
        alpha = 0.12;
      case 'Ink':
        center = Alignment.center;
        accent = Colors.transparent;
        alpha = 0;
        base = colors.surface;
      case 'Plain':
        center = Alignment.center;
        accent = Colors.transparent;
        alpha = 0;
      default: // Orbit
        center = Alignment.topRight;
        accent = VoxPalette.violet;
        alpha = 0.14;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: base,
        gradient: alpha > 0
            ? RadialGradient(
                center: center,
                radius: 1.1,
                colors: [
                  accent.withValues(alpha: alpha),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.65],
              )
            : null,
      ),
      child: child,
    );
  }
}

class _StaticWallpaperPainter extends CustomPainter {
  const new({required this.bg, required this.stripe});

  final Color bg;
  final Color stripe;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final paint = Paint()
      ..color = stripe
      ..strokeWidth = 1.0;
    const step = 15.0;
    for (var d = -size.height; d < size.width + size.height; d += step) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d - size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_StaticWallpaperPainter oldDelegate) =>
      oldDelegate.bg != bg || oldDelegate.stripe != stripe;
}

Widget _conversationReactionIcon(String emoji, {double size = 16}) {
  final (icon, color) = switch (emoji) {
    '🔥' => (Icons.local_fire_department_rounded, const Color(0xFFFF6B3D)),
    '💜' => (Icons.favorite_rounded, VoxPalette.violet),
    '🙌' => (Icons.celebration_rounded, const Color(0xFFFFB84D)),
    '😭' => (Icons.water_drop_rounded, VoxPalette.cyan),
    '🕺' => (Icons.music_note_rounded, VoxPalette.magenta),
    '🪩' => (Icons.album_rounded, VoxPalette.violet),
    '✨' => (Icons.auto_awesome_rounded, const Color(0xFFFFD166)),
    _ => (Icons.favorite_rounded, VoxPalette.violet),
  };
  return Icon(icon, size: size, color: color);
}
