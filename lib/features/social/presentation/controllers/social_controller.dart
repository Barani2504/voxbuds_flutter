import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    return UserProfileState(
      displayName: social.myName,
      username: social.myUsername,
      bio: social.myBio,
      crew: CrewIdentity.forUserId('me'),
      inviteCode: social.myInviteCode,
      onboardingComplete: true,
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

  @override
  ChatsState build() {
    final social = ref.read(socialRepositoryProvider);
    ref.onDispose(() {
      for (final timer in _pendingTimers) {
        timer.cancel();
      }
      _pendingTimers.clear();
    });

    final initialMessages = <String, List<ChatMessage>>{};
    for (final thread in social.initialThreads) {
      initialMessages[thread.id] = social.messagesForChat(thread.id);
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
    state = state.copyWith(
      threads: state.threads
          .map((t) => t.id == chatId ? t.copyWith(unreadCount: 0) : t)
          .toList(),
    );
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
    state = state.copyWith(
      threads: state.threads
          .map((t) => ids.contains(t.id) ? t.copyWith(pinned: !t.pinned) : t)
          .toList(),
      selectedThreadIds: const {},
    );
  }

  /// Mutes/unmutes a thread or selection.
  void toggleMuteThreads(Set<String> ids) {
    state = state.copyWith(
      threads: state.threads
          .map((t) => ids.contains(t.id) ? t.copyWith(muted: !t.muted) : t)
          .toList(),
      selectedThreadIds: const {},
    );
  }

  /// Archives or unarchives threads.
  void toggleArchiveThreads(Set<String> ids) {
    state = state.copyWith(
      threads: state.threads
          .map(
            (t) => ids.contains(t.id) ? t.copyWith(archived: !t.archived) : t,
          )
          .toList(),
      selectedThreadIds: const {},
    );
  }

  /// Updates disappearing message TTL policy for [chatId].
  void setDisappearingPolicy(String chatId, DisappearingPolicy policy) {
    state = state.copyWith(
      threads: state.threads
          .map((t) => t.id == chatId ? t.copyWith(disappearing: policy) : t)
          .toList(),
    );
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

    state = state.copyWith(
      messagesByChat: {
        ...state.messagesByChat,
        chatId: [...existing, message],
      },
      threads: state.threads
          .map(
            (t) => t.id == chatId
                ? t.copyWith(previewText: preview, timeLabel: 'Now')
                : t,
          )
          .toList(),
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
    unawaited(
      ref
          .read(supabaseBackendProvider)
          .syncChatMessage(threadId: chatId, message: message),
    );
    return id;
  }

  /// Toggles a reaction emoji on a message.
  void toggleReaction(String chatId, String messageId, String emoji) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    state = state.copyWith(
      messagesByChat: {
        ...state.messagesByChat,
        chatId: list.map((m) {
          if (m.id != messageId) return m;
          return m.copyWith(reactions: [...m.reactions, emoji]);
        }).toList(),
      },
    );
  }

  /// Stars or unstars a message.
  void toggleStar(String chatId, String messageId) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    state = state.copyWith(
      messagesByChat: {
        ...state.messagesByChat,
        chatId: list
            .map((m) => m.id == messageId ? m.copyWith(starred: !m.starred) : m)
            .toList(),
      },
    );
  }

  /// Marks a best-effort view-once item as opened.
  void openViewOnce(String chatId, String messageId) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    state = state.copyWith(
      messagesByChat: {
        ...state.messagesByChat,
        chatId: list
            .map(
              (m) => m.id == messageId
                  ? m.copyWith(viewOnceOpened: true, text: 'Opened')
                  : m,
            )
            .toList(),
      },
    );
  }

  /// Casts a vote on an inline poll message.
  void votePoll(String chatId, String messageId, int optionIndex) {
    final list = state.messagesByChat[chatId];
    if (list == null) return;
    state = state.copyWith(
      messagesByChat: {
        ...state.messagesByChat,
        chatId: list.map((m) {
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
          return m.copyWith(pollOptions: updated);
        }).toList(),
      },
    );
  }

  /// Records an in-app UGC report for moderation review.
  void submitReport(String targetDescription, String reason) {
    state = state.copyWith(
      reportsSubmitted: [
        ...state.reportsSubmitted,
        '$targetDescription: $reason',
      ],
    );
  }

  /// Blocks a friend or thread contact.
  void blockUser(FriendRequestItem user) {
    if (state.blockedUsers.any((b) => b.id == user.id)) return;
    state = state.copyWith(
      blockedUsers: [...state.blockedUsers, user],
      threads: state.threads.where((t) => t.friendId != user.id).toList(),
    );
  }

  /// Unblocks a user.
  void unblockUser(String userId) {
    state = state.copyWith(
      blockedUsers: state.blockedUsers.where((b) => b.id != userId).toList(),
    );
  }

  /// Accepts an incoming friend request.
  void acceptRequest(String requestId) {
    state = state.copyWith(
      incomingRequests: state.incomingRequests
          .where((r) => r.id != requestId)
          .toList(),
    );
  }

  /// Declines an incoming friend request.
  void declineRequest(String requestId) {
    state = state.copyWith(
      incomingRequests: state.incomingRequests
          .where((r) => r.id != requestId)
          .toList(),
    );
  }

  /// Opts into or declines hashed contact sync gracefully.
  void setContactSyncAllowed(bool allowed) {
    state = state.copyWith(contactSyncAllowed: allowed);
  }

  /// Sends a friend request to a suggested person.
  void sendFriendRequest(FriendRequestItem person) {
    if (state.sentRequests.any((s) => s.id == person.id)) return;
    state = state.copyWith(sentRequests: [...state.sentRequests, person]);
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

  /// Toggles tactile haptics.
  void setHaptics(bool value) => state = state.copyWith(hapticsEnabled: value);

  /// Toggles simulated/manual Low Power Mode (`MotionLevel` clamps to Gentle).
  void setLowPower(bool value) {
    state = state.copyWith(lowPowerEnabled: value);
    ref.read(motionLevelProvider.notifier).setUserLowPower(value);
  }

  /// Toggles Focus Flow (`MotionLevel` clamps to Gentle).
  void setFocusFlow(bool value) {
    state = state.copyWith(focusFlowEnabled: value);
    ref.read(motionLevelProvider.notifier).setFocusFlow(value);
  }

  /// Sets crossfade duration in seconds (`0..12`).
  void setCrossfade(int seconds) =>
      state = state.copyWith(crossfadeSeconds: seconds.clamp(0, 12));

  /// Toggles gapless playback.
  void setGapless(bool value) => state = state.copyWith(gaplessPlayback: value);

  /// Toggles loudness normalization.
  void setNormalize(bool value) =>
      state = state.copyWith(normalizeVolume: value);

  /// Toggles live listening status sharing.
  void setShareActivity(bool value) =>
      state = state.copyWith(shareActivity: value);

  /// Toggles private 6-hour listening session.
  void setPrivateSession(bool value) =>
      state = state.copyWith(privateSession: value);

  /// Toggles Wi-Fi only downloads.
  void setWifiOnly(bool value) =>
      state = state.copyWith(wifiOnlyDownloads: value);

  /// Updates Wi-Fi streaming quality tier.
  void setWifiQuality(AudioQualityTier tier) =>
      state = state.copyWith(wifiQuality: tier);

  /// Updates cellular streaming quality tier.
  void setCellularQuality(AudioQualityTier tier) =>
      state = state.copyWith(cellularQuality: tier);
}
