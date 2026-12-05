import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/home/presentation/controllers/daily_drop_controller.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/social/domain/social_models.dart';

/// User profile & onboarding state.
@immutable
class UserProfileState {
  const new({
    required this.displayName,
    required this.username,
    required this.bio,
    required this.crew,
    required this.inviteCode,
    required this.onboardingComplete,
    this.welcomePartnerName,
    this.welcomeCompatibility,
  });

  final String displayName;
  final String username;
  final String bio;
  final CrewIdentity crew;
  final String inviteCode;
  final bool onboardingComplete;
  final String? welcomePartnerName;
  final int? welcomeCompatibility;

  UserProfileState copyWith({
    String? displayName,
    String? username,
    String? bio,
    CrewIdentity? crew,
    String? inviteCode,
    bool? onboardingComplete,
    String? welcomePartnerName,
    int? welcomeCompatibility,
  }) {
    return UserProfileState(
      displayName: displayName ?? this.displayName,
      username: username ?? this.username,
      bio: bio ?? this.bio,
      crew: crew ?? this.crew,
      inviteCode: inviteCode ?? this.inviteCode,
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      welcomePartnerName: welcomePartnerName ?? this.welcomePartnerName,
      welcomeCompatibility: welcomeCompatibility ?? this.welcomeCompatibility,
    );
  }
}

/// Manages signed-in user profile, deterministic crew identity, and invite code.
final userProfileControllerProvider =
    NotifierProvider<UserProfileController, UserProfileState>(
      UserProfileController.new,
    );

/// Profile state controller.
class UserProfileController extends Notifier<UserProfileState> {
  int _codeRotation = 0;

  @override
  UserProfileState build() {
    final social = ref.read(socialRepositoryProvider);
    if (!isFlutterTestEnv) {
      unawaited(_hydrateProfile());
    }
    return UserProfileState(
      displayName: social.myName,
      username: social.myUsername,
      bio: social.myBio,
      crew: CrewIdentity.forUserId('me'),
      inviteCode: social.myInviteCode,
      onboardingComplete: true,
    );
  }

  Future<void> _hydrateProfile() async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;
    final remote = await backend.fetchProfile();
    if (!ref.mounted || remote == null) return;
    state = state.copyWith(
      displayName: remote.displayName,
      username: remote.username,
      bio: remote.bio,
      crew: remote.crew,
      inviteCode: remote.inviteCode.isNotEmpty
          ? remote.inviteCode
          : state.inviteCode,
    );
  }

  void _syncProfile() {
    unawaited(
      ref.read(supabaseBackendProvider).syncProfile(
        id: 'me',
        displayName: state.displayName,
        username: state.username,
        bio: state.bio,
        crewId: state.crew.name,
        inviteCode: state.inviteCode,
      ),
    );
  }

  /// Changes the user's flat crew identity color.
  void setCrew(CrewIdentity crew) {
    state = state.copyWith(crew: crew);
    _syncProfile();
  }

  /// Updates user bio text.
  void updateProfile({String? displayName, String? bio}) {
    state = state.copyWith(
      displayName: displayName?.trim().isNotEmpty ?? false
          ? displayName!.trim()
          : state.displayName,
      bio: bio?.trim() ?? state.bio,
    );
    _syncProfile();
  }

  /// Rotates the user's 8-char unambiguous invite code.
  void regenerateInviteCode() {
    _codeRotation++;
    state = state.copyWith(
      inviteCode: InviteCodeCodec.deterministicFor(
        state.username,
        rotation: _codeRotation,
      ),
    );
    _syncProfile();
  }

  /// Marks onboarding complete with optional invite partner compatibility.
  void completeOnboarding({
    String? welcomePartnerName,
    int? welcomeCompatibility,
  }) {
    state = state.copyWith(
      onboardingComplete: true,
      welcomePartnerName: welcomePartnerName,
      welcomeCompatibility: welcomeCompatibility,
    );
  }

  /// Resets profile state for in-app account deletion.
  void deleteAccount() {
    state = UserProfileState(
      displayName: 'Deleted listener',
      username: 'deleted',
      bio: '',
      crew: CrewIdentity.sky,
      inviteCode: InviteCodeCodec.deterministicFor('deleted'),
      onboardingComplete: false,
    );
  }
}

/// Filter options on Chats hub.
enum ChatsFilter {
  all('All'),
  unread('Unread'),
  favorites('Favorites'),
  groups('Groups');

  new(this.label);

  final String label;
}

/// Social messaging, contacts, requests, and UGC safety state.
@immutable
class ChatsState {
  const new({
    required this.threads,
    required this.messagesByChat,
    required this.drafts,
    required this.filter,
    required this.viewingArchived,
    required this.selectedThreadIds,
    required this.incomingRequests,
    required this.sentRequests,
    required this.suggestedFriends,
    required this.blockedUsers,
    required this.contactSyncAllowed,
    required this.reportsSubmitted,
  });

  final List<ChatThread> threads;
  final Map<String, List<ChatMessage>> messagesByChat;
  final Map<String, String> drafts;
  final ChatsFilter filter;
  final bool viewingArchived;
  final Set<String> selectedThreadIds;
  final List<FriendRequestItem> incomingRequests;
  final List<FriendRequestItem> sentRequests;
  final List<FriendRequestItem> suggestedFriends;
  final List<FriendRequestItem> blockedUsers;
  final bool contactSyncAllowed;
  final List<String> reportsSubmitted;

  int get totalUnreadCount => threads
      .where((t) => !t.archived)
      .fold<int>(0, (sum, t) => sum + (t.unreadCount > 0 ? 1 : 0));

  ChatsState copyWith({
    List<ChatThread>? threads,
    Map<String, List<ChatMessage>>? messagesByChat,
    Map<String, String>? drafts,
    ChatsFilter? filter,
    bool? viewingArchived,
    Set<String>? selectedThreadIds,
    List<FriendRequestItem>? incomingRequests,
    List<FriendRequestItem>? sentRequests,
    List<FriendRequestItem>? suggestedFriends,
    List<FriendRequestItem>? blockedUsers,
    bool? contactSyncAllowed,
    List<String>? reportsSubmitted,
  }) {
    return ChatsState(
      threads: threads ?? this.threads,
      messagesByChat: messagesByChat ?? this.messagesByChat,
      drafts: drafts ?? this.drafts,
      filter: filter ?? this.filter,
      viewingArchived: viewingArchived ?? this.viewingArchived,
      selectedThreadIds: selectedThreadIds ?? this.selectedThreadIds,
      incomingRequests: incomingRequests ?? this.incomingRequests,
      sentRequests: sentRequests ?? this.sentRequests,
      suggestedFriends: suggestedFriends ?? this.suggestedFriends,
      blockedUsers: blockedUsers ?? this.blockedUsers,
      contactSyncAllowed: contactSyncAllowed ?? this.contactSyncAllowed,
      reportsSubmitted: reportsSubmitted ?? this.reportsSubmitted,
    );
  }
}

/// Manages conversations, Echo ticks, TTL disappearing policy, Contacts, & UGC.
final chatsControllerProvider = NotifierProvider<ChatsController, ChatsState>(
  ChatsController.new,
);

/// Messaging & contacts controller.
class ChatsController extends Notifier<ChatsState> {
  final List<Timer> _pendingTimers = <Timer>[];
  RealtimeChannel? _rtChannel;

  @override
  ChatsState build() {
    final social = ref.read(socialRepositoryProvider);
    final backend = ref.read(supabaseBackendProvider);
    ref.onDispose(() {
      for (final timer in _pendingTimers) {
        timer.cancel();
      }
      _pendingTimers.clear();
      unawaited(backend.removeChannel(_rtChannel));
    });

    final initialMessages = <String, List<ChatMessage>>{};
    for (final thread in social.initialThreads) {
      initialMessages[thread.id] = social.messagesForChat(thread.id);
    }

    if (!isFlutterTestEnv) {
      unawaited(_hydrateAndSubscribeChats());
    }

    return ChatsState(
      threads: social.initialThreads,
      messagesByChat: initialMessages,
      drafts: const {'c4': 'Which album was that bridge on again?'},
      filter: ChatsFilter.all,
      viewingArchived: false,
      selectedThreadIds: const {},
      incomingRequests: social.incomingRequests,
      sentRequests: social.sentRequests,
      suggestedFriends: social.suggestedFriends,
      blockedUsers: social.initialBlockedUsers,
      contactSyncAllowed: false,
      reportsSubmitted: const [],
    );
  }

  Future<void> _hydrateAndSubscribeChats() async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;

    final remoteThreads = await backend.fetchChatThreads();
    final remoteMessages = await backend.fetchAllChatMessages();
    final remoteFriendships = await backend.fetchFriendships();
    if (!ref.mounted) return;

    if (remoteThreads != null && remoteThreads.isNotEmpty) {
      final mergedMap = Map<String, List<ChatMessage>>.from(
        state.messagesByChat,
      );
      if (remoteMessages != null) {
        for (final entry in remoteMessages.entries) {
          mergedMap[entry.key] = entry.value;
        }
      }
      state = state.copyWith(threads: remoteThreads, messagesByChat: mergedMap);
    } else if (remoteMessages != null && remoteMessages.isNotEmpty) {
      state = state.copyWith(
        messagesByChat: {...state.messagesByChat, ...remoteMessages},
      );
    }

    if (remoteFriendships != null && remoteFriendships.isNotEmpty) {
      state = state.copyWith(
        incomingRequests: [
          for (final f in remoteFriendships)
            if (f.kind == 'incoming') f.item,
        ],
        sentRequests: [
          for (final f in remoteFriendships)
            if (f.kind == 'sent') f.item,
        ],
        suggestedFriends: [
          for (final f in remoteFriendships)
            if (f.kind == 'suggested') f.item,
        ],
        blockedUsers: [
          for (final f in remoteFriendships)
            if (f.kind == 'blocked') f.item,
        ],
      );
    }

    _rtChannel ??= backend.subscribeToChatMessages((threadId, message) {
      if (!ref.mounted) return;
      final list = List<ChatMessage>.from(
        state.messagesByChat[threadId] ?? const <ChatMessage>[],
      );
      final idx = list.indexWhere((m) => m.id == message.id);
      if (idx >= 0) {
        list[idx] = message;
      } else {
        list.add(message);
      }
      final preview = switch (message.type) {
        ChatMessageType.song => message.text ?? 'Shared a song',
        ChatMessageType.voice =>
          'Voice note, ${message.voiceDurationSeconds ?? 6}s',
        _ => message.text ?? 'Message',
      };
      state = state.copyWith(
        messagesByChat: {...state.messagesByChat, threadId: list},
        threads: state.threads
            .map(
              (t) => t.id == threadId
                  ? t.copyWith(previewText: preview, timeLabel: message.timeLabel)
                  : t,
            )
            .toList(),
      );
    });
  }

  void _syncThreads(Iterable<ChatThread> threads) {
    final backend = ref.read(supabaseBackendProvider);
    for (final t in threads) {
      unawaited(backend.syncChatThread(t));
    }
  }

  /// Selects a filter pill on Chats.
  void setFilter(ChatsFilter filter) {
    state = state.copyWith(filter: filter);
  }

  /// Toggles archived chats folder view.
  void setViewingArchived(bool archived) {
    state = state.copyWith(viewingArchived: archived);
  }

  /// Marks all messages read in [chatId].
  void markRead(String chatId) {
    final nextThreads = state.threads
        .map((t) => t.id == chatId ? t.copyWith(unreadCount: 0) : t)
        .toList();
    state = state.copyWith(threads: nextThreads);
    _syncThreads(nextThreads.where((t) => t.id == chatId));
  }

  /// Toggles selection for multi-select actions.
  void toggleSelected(String chatId) {
    final next = {...state.selectedThreadIds};
    if (!next.remove(chatId)) next.add(chatId);
    state = state.copyWith(selectedThreadIds: next);
  }

  /// Clears multi-select mode.
  void clearSelection() {
    state = state.copyWith(selectedThreadIds: const {});
  }

  /// Pins/unpins selected chats.
  void togglePinThreads(Set<String> ids) {
    final nextThreads = state.threads
        .map((t) => ids.contains(t.id) ? t.copyWith(pinned: !t.pinned) : t)
        .toList();
    state = state.copyWith(threads: nextThreads, selectedThreadIds: const {});
    _syncThreads(nextThreads.where((t) => ids.contains(t.id)));
  }

  /// Mutes/unmutes a thread or selection.
  void toggleMuteThreads(Set<String> ids) {
    final nextThreads = state.threads
        .map((t) => ids.contains(t.id) ? t.copyWith(muted: !t.muted) : t)
        .toList();
    state = state.copyWith(threads: nextThreads, selectedThreadIds: const {});
    _syncThreads(nextThreads.where((t) => ids.contains(t.id)));
  }

  /// Archives or unarchives threads.
  void toggleArchiveThreads(Set<String> ids) {
    final nextThreads = state.threads
        .map(
          (t) => ids.contains(t.id) ? t.copyWith(archived: !t.archived) : t,
        )
        .toList();
    state = state.copyWith(threads: nextThreads, selectedThreadIds: const {});
    _syncThreads(nextThreads.where((t) => ids.contains(t.id)));
  }

  /// Updates disappearing message TTL policy for [chatId].
  void setDisappearingPolicy(String chatId, DisappearingPolicy policy) {
    final nextThreads = state.threads
        .map((t) => t.id == chatId ? t.copyWith(disappearing: policy) : t)
        .toList();
    state = state.copyWith(threads: nextThreads);
    _syncThreads(nextThreads.where((t) => t.id == chatId));
  }

  /// Saves draft text for [chatId].
  void setDraft(String chatId, String draft) {
    state = state.copyWith(drafts: {...state.drafts, chatId: draft});
  }

  /// Sends a text, song, voice note, or Echo message and simulates Echo ticks.
  String sendMessage({
    required String chatId,
    required ChatMessageType type,
    String? text,
    String? songId,
    String? replyToId,
    int? echoAtSeconds,
    String? echoEmoji,
    int? voiceDurationSeconds,
    String? transcript,
  }) {
    final id = 'msg_${DateTime.now().microsecondsSinceEpoch}';
    final message = ChatMessage(
      id: id,
      senderId: 'me',
      type: type,
      dayLabel: 'Today',
      timeLabel: 'Now',
      text: text,
      songId: songId,
      replyToId: replyToId,
      echoAtSeconds: echoAtSeconds,
      echoEmoji: echoEmoji,
      voiceDurationSeconds: voiceDurationSeconds,
      transcript: transcript,
      tick: EchoTickState.sending,
    );
    final existing = state.messagesByChat[chatId] ?? const <ChatMessage>[];
    final preview = switch (type) {
      ChatMessageType.song => text ?? 'Shared a song',
      ChatMessageType.voice => 'Voice note, ${voiceDurationSeconds ?? 6}s',
      _ => text ?? 'Message',
    };

    final nextThreads = state.threads
        .map(
          (t) => t.id == chatId
              ? t.copyWith(previewText: preview, timeLabel: 'Now')
              : t,
        )
        .toList();

    state = state.copyWith(
      messagesByChat: {
        ...state.messagesByChat,
        chatId: [...existing, message],
      },
      threads: nextThreads,
    );

    void scheduleTick(EchoTickState nextTick, int ms) {
      late final Timer timer;
      timer = Timer(Duration(milliseconds: ms), () {
        _pendingTimers.remove(timer);
        final list = state.messagesByChat[chatId];
        if (list == null) return;
        state = state.copyWith(
          messagesByChat: {
            ...state.messagesByChat,
            chatId: list
                .map((m) => m.id == id ? m.copyWith(tick: nextTick) : m)
                .toList(),
          },
        );
      });
      _pendingTimers.add(timer);
    }

    scheduleTick(EchoTickState.sent, 350);
    scheduleTick(EchoTickState.delivered, 750);
    scheduleTick(EchoTickState.read, 1200);
    final backend = ref.read(supabaseBackendProvider);
    unawaited(backend.syncChatMessage(threadId: chatId, message: message));
    _syncThreads(nextThreads.where((t) => t.id == chatId));
    return id;
  }

  /// Toggles a reaction emoji on a message.
  void toggleReaction(String chatId, String messageId, String emoji) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    ChatMessage? updatedMsg;
    final nextList = list.map((m) {
      if (m.id != messageId) return m;
      updatedMsg = m.copyWith(reactions: [...m.reactions, emoji]);
      return updatedMsg!;
    }).toList();
    state = state.copyWith(
      messagesByChat: {...state.messagesByChat, chatId: nextList},
    );
    if (updatedMsg != null) {
      unawaited(
        ref
            .read(supabaseBackendProvider)
            .syncChatMessage(threadId: chatId, message: updatedMsg!),
      );
    }
  }

  /// Stars or unstars a message.
  void toggleStar(String chatId, String messageId) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    ChatMessage? updatedMsg;
    final nextList = list.map((m) {
      if (m.id != messageId) return m;
      updatedMsg = m.copyWith(starred: !m.starred);
      return updatedMsg!;
    }).toList();
    state = state.copyWith(
      messagesByChat: {...state.messagesByChat, chatId: nextList},
    );
    if (updatedMsg != null) {
      unawaited(
        ref
            .read(supabaseBackendProvider)
            .syncChatMessage(threadId: chatId, message: updatedMsg!),
      );
    }
  }

  /// Marks a best-effort view-once item as opened.
  void openViewOnce(String chatId, String messageId) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    ChatMessage? updatedMsg;
    final nextList = list.map((m) {
      if (m.id != messageId) return m;
      updatedMsg = m.copyWith(viewOnceOpened: true, text: 'Opened');
      return updatedMsg!;
    }).toList();
    state = state.copyWith(
      messagesByChat: {...state.messagesByChat, chatId: nextList},
    );
    if (updatedMsg != null) {
      unawaited(
        ref
            .read(supabaseBackendProvider)
            .syncChatMessage(threadId: chatId, message: updatedMsg!),
      );
    }
  }

  /// Casts a vote on an inline poll message.
  void votePoll(String chatId, String messageId, int optionIndex) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    ChatMessage? updatedMsg;
    final nextList = list.map((m) {
      if (m.id != messageId || optionIndex >= m.pollOptions.length) {
        return m;
      }
      final updated = <ChatPollOption>[];
      for (var i = 0; i < m.pollOptions.length; i++) {
        final opt = m.pollOptions[i];
        final cleaned = opt.voterIds.where((id) => id != 'me').toList();
        updated.add(
          ChatPollOption(
            label: opt.label,
            voterIds: i == optionIndex ? [...cleaned, 'me'] : cleaned,
          ),
        );
      }
      updatedMsg = m.copyWith(pollOptions: updated);
      return updatedMsg!;
    }).toList();
    state = state.copyWith(
      messagesByChat: {...state.messagesByChat, chatId: nextList},
    );
    if (updatedMsg != null) {
      unawaited(
        ref
            .read(supabaseBackendProvider)
            .syncChatMessage(threadId: chatId, message: updatedMsg!),
      );
    }
  }

  /// Records an in-app UGC report for moderation review.
  void submitReport(String targetDescription, String reason) {
    state = state.copyWith(
      reportsSubmitted: [
        ...state.reportsSubmitted,
        '$targetDescription: $reason',
      ],
    );
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .submitReport(targetDescription: targetDescription, reason: reason),
    );
  }

  /// Blocks a friend or thread contact.
  void blockUser(FriendRequestItem user) {
    if (state.blockedUsers.any((b) => b.id == user.id)) return;
    state = state.copyWith(
      blockedUsers: [...state.blockedUsers, user],
      threads: state.threads.where((t) => t.friendId != user.id).toList(),
    );
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .syncFriendship(
            RemoteFriendshipRecord(id: user.id, kind: 'blocked', item: user),
          ),
    );
  }

  /// Unblocks a user.
  void unblockUser(String userId) {
    state = state.copyWith(
      blockedUsers: state.blockedUsers.where((b) => b.id != userId).toList(),
    );
    unawaited(ref.read(supabaseBackendProvider).deleteFriendship(userId));
  }

  /// Accepts an incoming friend request.
  void acceptRequest(String requestId) {
    final accepted = state.incomingRequests
        .where((r) => r.id == requestId)
        .firstOrNull;
    state = state.copyWith(
      incomingRequests: state.incomingRequests
          .where((r) => r.id != requestId)
          .toList(),
    );
    if (accepted != null) {
      unawaited(
        ref
            .read(supabaseBackendProvider)
            .syncFriendship(
              RemoteFriendshipRecord(
                id: accepted.id,
                kind: 'friend',
                item: accepted,
              ),
            ),
      );
    }
  }

  /// Declines an incoming friend request.
  void declineRequest(String requestId) {
    state = state.copyWith(
      incomingRequests: state.incomingRequests
          .where((r) => r.id != requestId)
          .toList(),
    );
    unawaited(ref.read(supabaseBackendProvider).deleteFriendship(requestId));
  }

  /// Opts into or declines hashed contact sync gracefully.
  void setContactSyncAllowed(bool allowed) {
    state = state.copyWith(contactSyncAllowed: allowed);
  }

  /// Sends a friend request to a suggested person.
  void sendFriendRequest(FriendRequestItem person) {
    if (state.sentRequests.any((s) => s.id == person.id)) return;
    state = state.copyWith(sentRequests: [...state.sentRequests, person]);
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .syncFriendship(
            RemoteFriendshipRecord(id: person.id, kind: 'sent', item: person),
          ),
    );
  }

  /// Validates and redeems an 8-char unambiguous invite code.
  String? redeemInviteCode(String rawCode) {
    final normalized = InviteCodeCodec.normalize(rawCode);
    if (!InviteCodeCodec.isValidFormat(normalized)) return null;
    final friend = FriendRequestItem(
      id: 'inv_$normalized',
      name: 'Tia Morales',
      username: 'tiamusic',
      crew: CrewIdentity.forUserId(normalized),
      mutualFriends: 1,
      matchPercent: 89,
    );
    state = state.copyWith(
      incomingRequests: [friend, ...state.incomingRequests],
    );
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .syncFriendship(
            RemoteFriendshipRecord(
              id: friend.id,
              kind: 'incoming',
              item: friend,
            ),
          ),
    );
    return friend.name;
  }
}

/// Application preferences backing `SettingsScreen`.
@immutable
class SettingsState {
  const new({
    required this.hapticsEnabled,
    required this.lowPowerEnabled,
    required this.focusFlowEnabled,
    required this.crossfadeSeconds,
    required this.gaplessPlayback,
    required this.normalizeVolume,
    required this.shareActivity,
    required this.privateSession,
    required this.wifiOnlyDownloads,
    required this.wifiQuality,
    required this.cellularQuality,
  });

  final bool hapticsEnabled;
  final bool lowPowerEnabled;
  final bool focusFlowEnabled;
  final int crossfadeSeconds;
  final bool gaplessPlayback;
  final bool normalizeVolume;
  final bool shareActivity;
  final bool privateSession;
  final bool wifiOnlyDownloads;
  final AudioQualityTier wifiQuality;
  final AudioQualityTier cellularQuality;

  SettingsState copyWith({
    bool? hapticsEnabled,
    bool? lowPowerEnabled,
    bool? focusFlowEnabled,
    int? crossfadeSeconds,
    bool? gaplessPlayback,
    bool? normalizeVolume,
    bool? shareActivity,
    bool? privateSession,
    bool? wifiOnlyDownloads,
    AudioQualityTier? wifiQuality,
    AudioQualityTier? cellularQuality,
  }) {
    return SettingsState(
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      lowPowerEnabled: lowPowerEnabled ?? this.lowPowerEnabled,
      focusFlowEnabled: focusFlowEnabled ?? this.focusFlowEnabled,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      gaplessPlayback: gaplessPlayback ?? this.gaplessPlayback,
      normalizeVolume: normalizeVolume ?? this.normalizeVolume,
      shareActivity: shareActivity ?? this.shareActivity,
      privateSession: privateSession ?? this.privateSession,
      wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
      wifiQuality: wifiQuality ?? this.wifiQuality,
      cellularQuality: cellularQuality ?? this.cellularQuality,
    );
  }
}

/// Settings state provider wired to `MotionLevelNotifier` and `PlayerController`.
final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);

/// Settings state controller.
class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() {
    if (!isFlutterTestEnv) {
      unawaited(_hydrateSettings());
    }
    return const SettingsState(
      hapticsEnabled: true,
      lowPowerEnabled: false,
      focusFlowEnabled: false,
      crossfadeSeconds: 6,
      gaplessPlayback: true,
      normalizeVolume: true,
      shareActivity: true,
      privateSession: false,
      wifiOnlyDownloads: true,
      wifiQuality: AudioQualityTier.lossless,
      cellularQuality: AudioQualityTier.high,
    );
  }

  Future<void> _hydrateSettings() async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;
    final userState = await backend.fetchUserState();
    if (!ref.mounted || userState == null || userState.settingsJson.isEmpty) {
      return;
    }
    final json = userState.settingsJson;
    final nextLowPower = json['lowPowerEnabled'] as bool? ?? state.lowPowerEnabled;
    final nextFocus = json['focusFlowEnabled'] as bool? ?? state.focusFlowEnabled;
    state = state.copyWith(
      hapticsEnabled: json['hapticsEnabled'] as bool?,
      lowPowerEnabled: nextLowPower,
      focusFlowEnabled: nextFocus,
      crossfadeSeconds: (json['crossfadeSeconds'] as num?)?.toInt(),
      gaplessPlayback: json['gaplessPlayback'] as bool?,
      normalizeVolume: json['normalizeVolume'] as bool?,
      shareActivity: json['shareActivity'] as bool?,
      privateSession: json['privateSession'] as bool?,
      wifiOnlyDownloads: json['wifiOnlyDownloads'] as bool?,
    );
    ref.read(motionLevelProvider.notifier).setUserLowPower(nextLowPower);
    ref.read(motionLevelProvider.notifier).setFocusFlow(nextFocus);
  }

  void _syncSettings() {
    unawaited(
      ref.read(supabaseBackendProvider).syncUserState(
        settingsJson: {
          'hapticsEnabled': state.hapticsEnabled,
          'lowPowerEnabled': state.lowPowerEnabled,
          'focusFlowEnabled': state.focusFlowEnabled,
          'crossfadeSeconds': state.crossfadeSeconds,
          'gaplessPlayback': state.gaplessPlayback,
          'normalizeVolume': state.normalizeVolume,
          'shareActivity': state.shareActivity,
          'privateSession': state.privateSession,
          'wifiOnlyDownloads': state.wifiOnlyDownloads,
          'wifiQuality': state.wifiQuality.name,
          'cellularQuality': state.cellularQuality.name,
        },
      ),
    );
  }

  /// Toggles tactile haptics.
  void setHaptics(bool value) {
    state = state.copyWith(hapticsEnabled: value);
    _syncSettings();
  }

  /// Toggles simulated/manual Low Power Mode (`MotionLevel` clamps to Gentle).
  void setLowPower(bool value) {
    state = state.copyWith(lowPowerEnabled: value);
    ref.read(motionLevelProvider.notifier).setUserLowPower(value);
    _syncSettings();
  }

  /// Toggles Focus Flow (`MotionLevel` clamps to Gentle).
  void setFocusFlow(bool value) {
    state = state.copyWith(focusFlowEnabled: value);
    ref.read(motionLevelProvider.notifier).setFocusFlow(value);
    _syncSettings();
  }

  /// Sets crossfade duration in seconds (`0..12`).
  void setCrossfade(int seconds) {
    state = state.copyWith(crossfadeSeconds: seconds.clamp(0, 12));
    _syncSettings();
  }

  /// Toggles gapless playback.
  void setGapless(bool value) {
    state = state.copyWith(gaplessPlayback: value);
    _syncSettings();
  }

  /// Toggles loudness normalization.
  void setNormalize(bool value) {
    state = state.copyWith(normalizeVolume: value);
    _syncSettings();
  }

  /// Toggles live listening status sharing.
  void setShareActivity(bool value) {
    state = state.copyWith(shareActivity: value);
    _syncSettings();
  }

  /// Toggles private 6-hour listening session.
  void setPrivateSession(bool value) {
    state = state.copyWith(privateSession: value);
    _syncSettings();
  }

  /// Toggles Wi-Fi only downloads.
  void setWifiOnly(bool value) {
    state = state.copyWith(wifiOnlyDownloads: value);
    _syncSettings();
  }

  /// Updates Wi-Fi streaming quality tier.
  void setWifiQuality(AudioQualityTier tier) {
    state = state.copyWith(wifiQuality: tier);
    _syncSettings();
  }

  /// Updates cellular streaming quality tier.
  void setCellularQuality(AudioQualityTier tier) {
    state = state.copyWith(cellularQuality: tier);
    _syncSettings();
  }
}
