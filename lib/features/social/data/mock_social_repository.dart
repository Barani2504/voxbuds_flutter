import 'package:voxbuds/features/social/domain/social_models.dart';

/// Social repository contract covering chats, contacts, Daily Drops, and rooms.
abstract interface class SocialRepository {
  String get myName;
  String get myUsername;
  String get myBio;
  String get myInviteCode;
  List<ChatThread> get initialThreads;
  List<ChatMessage> messagesForChat(String chatId);
  List<ChatMusicBridgeItem> get fromChatBridges;
  List<FriendRequestItem> get incomingRequests;
  List<FriendRequestItem> get sentRequests;
  List<FriendRequestItem> get suggestedFriends;
  List<FriendRequestItem> get initialBlockedUsers;
  List<LiveRoomSummary> get liveNowRooms;
  List<DailyDropEntry> get friendDailyDrops;
}

/// Empty-by-default production [SocialRepository]; all real profiles, chats,
/// friendships, drops, and rooms hydrate dynamically from Supabase backend.
class MockSocialRepository implements SocialRepository {
  /// Creates an empty-default [MockSocialRepository].
  const new();

  @override
  String get myName => '';

  @override
  String get myUsername => '';

  @override
  String get myBio => '';

  @override
  String get myInviteCode => '';

  @override
  List<ChatThread> get initialThreads => const [];

  @override
  List<ChatMessage> messagesForChat(String chatId) => const [];

  @override
  List<ChatMusicBridgeItem> get fromChatBridges => const [];

  @override
  List<FriendRequestItem> get incomingRequests => const [];

  @override
  List<FriendRequestItem> get sentRequests => const [];

  @override
  List<FriendRequestItem> get suggestedFriends => const [];

  @override
  List<FriendRequestItem> get initialBlockedUsers => const [];

  @override
  List<LiveRoomSummary> get liveNowRooms => const [];

  @override
  List<DailyDropEntry> get friendDailyDrops => const [];
}
