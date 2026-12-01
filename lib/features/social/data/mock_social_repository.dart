// MOCKED: Seeded social threads, messages, friend requests, Daily Drop entries,
// and user profile fixtures. Replace with Cloud Firestore & Cloud Functions in Phase 4/5.

import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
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

/// Seeded social data ported from the prototype behind [SocialRepository].
class MockSocialRepository implements SocialRepository {
  const new();

  @override
  String get myName => 'Ari Vance';

  @override
  String get myUsername => 'arivox';

  @override
  String get myBio =>
      'Collector of late-night playlists. Will DJ your road trip.';

  @override
  String get myInviteCode => InviteCodeCodec.deterministicFor('arivox_v1');

  @override
  List<ChatThread> get initialThreads => [
    ChatThread(
      id: 'c1',
      kind: ChatKind.dm,
      title: 'Maya Chen',
      crew: CrewIdentity.forUserId('f1'),
      friendId: 'f1',
      previewText: 'Corazón Neón',
      timeLabel: '9:41 PM',
      unreadCount: 3,
      pinned: true,
      favorite: true,
    ),
    ChatThread(
      id: 'c2',
      kind: ChatKind.group,
      title: 'Road Trip Crew',
      crew: CrewIdentity.forUserId('c2'),
      memberIds: const ['me', 'f1', 'f2', 'f4', 'f9', 'f5'],
      previewText: 'Poll: Next song for the first hour?',
      timeLabel: '9:30 PM',
      unreadCount: 12,
      pinned: true,
      isLive: true,
    ),
    ChatThread(
      id: 'c3',
      kind: ChatKind.dm,
      title: 'Leo Okafor',
      crew: CrewIdentity.forUserId('f2'),
      friendId: 'f2',
      previewText: 'Voice note, 0:24',
      timeLabel: '8:12 PM',
      unreadCount: 1,
      isTyping: true,
    ),
    ChatThread(
      id: 'c4',
      kind: ChatKind.dm,
      title: 'Priya Nair',
      crew: CrewIdentity.forUserId('f3'),
      friendId: 'f3',
      previewText: 'That ambient album is unreal for studying',
      timeLabel: '7:55 PM',
      unreadCount: 0,
      favorite: true,
      lastTick: EchoTickState.read,
    ),
    ChatThread(
      id: 'c6',
      kind: ChatKind.dm,
      title: 'Noor Haddad',
      crew: CrewIdentity.forUserId('f5'),
      friendId: 'f5',
      previewText: 'Party Starter playlist',
      timeLabel: '6:40 PM',
      unreadCount: 0,
      lastTick: EchoTickState.delivered,
    ),
    ChatThread(
      id: 'c8',
      kind: ChatKind.group,
      title: 'Lo-fi Study Hall',
      crew: CrewIdentity.forUserId('c8'),
      memberIds: const ['me', 'f3', 'f6', 'f10'],
      previewText: 'Listening party, Sun 7 PM',
      timeLabel: 'Yesterday',
      unreadCount: 0,
      muted: true,
    ),
    ChatThread(
      id: 'c12',
      kind: ChatKind.dm,
      title: 'Ines Duarte',
      crew: CrewIdentity.forUserId('f8'),
      friendId: 'f8',
      previewText: 'Obrigada for the porch playlist!',
      timeLabel: 'Sun',
      unreadCount: 0,
      archived: true,
    ),
  ];

  @override
  List<ChatMessage> messagesForChat(String chatId) {
    if (chatId == 'c1') {
      return const [
        ChatMessage(
          id: 'm1',
          senderId: 'f1',
          type: ChatMessageType.text,
          dayLabel: 'Yesterday',
          timeLabel: '11:02 PM',
          text: 'Need a song for the drive tomorrow. Go.',
        ),
        ChatMessage(
          id: 'm2',
          senderId: 'me',
          type: ChatMessageType.song,
          dayLabel: 'Yesterday',
          timeLabel: '11:04 PM',
          songId: 's1',
          text: 'Trust me on the bridge',
          echoAtSeconds: 130,
          echoEmoji: '🔥',
          tick: EchoTickState.read,
          reactions: ['🔥'],
        ),
        ChatMessage(
          id: 'm4',
          senderId: 'f1',
          type: ChatMessageType.voice,
          dayLabel: 'Yesterday',
          timeLabel: '11:20 PM',
          voiceDurationSeconds: 14,
          transcript:
              'You were right about the bridge. Played it three times on loop.',
        ),
        ChatMessage(
          id: 'm6',
          senderId: 'me',
          type: ChatMessageType.text,
          dayLabel: 'Today',
          timeLabel: '6:20 PM',
          text: 'Tour night 2? Setting a presale alarm.',
          tick: EchoTickState.read,
          pinned: true,
        ),
        ChatMessage(
          id: 'm7',
          senderId: 'f1',
          type: ChatMessageType.text,
          dayLabel: 'Today',
          timeLabel: '6:21 PM',
          text: 'Deal.',
          replyToId: 'm6',
          reactions: ['💜'],
        ),
        ChatMessage(
          id: 'm8',
          senderId: 'f1',
          type: ChatMessageType.viewOnce,
          dayLabel: 'Today',
          timeLabel: '9:38 PM',
          text: 'Studio soundcheck clip',
        ),
        ChatMessage(
          id: 'm9',
          senderId: 'f1',
          type: ChatMessageType.song,
          dayLabel: 'Today',
          timeLabel: '9:40 PM',
          songId: 's11',
          text: 'The one from the taxi',
          echoAtSeconds: 74,
          echoEmoji: '😭',
        ),
      ];
    }

    if (chatId == 'c2') {
      return const [
        ChatMessage(
          id: 'g1',
          senderId: 'f2',
          type: ChatMessageType.text,
          dayLabel: 'Today',
          timeLabel: '6:02 PM',
          text: 'Van leaves 7 AM sharp. Aux rota is pinned.',
        ),
        ChatMessage(
          id: 'g2',
          senderId: 'f4',
          type: ChatMessageType.playlist,
          dayLabel: 'Today',
          timeLabel: '6:10 PM',
          playlistId: 'p2',
          text: 'Added my two for today',
        ),
        ChatMessage(
          id: 'g5',
          senderId: 'f1',
          type: ChatMessageType.event,
          dayLabel: 'Today',
          timeLabel: '7:30 PM',
          eventTitle: 'Pre-trip listening party',
          eventWhen: 'Sun 8:00 PM, Sync Room',
          eventGoingIds: ['f1', 'f2', 'f9', 'me'],
        ),
        ChatMessage(
          id: 'g6',
          senderId: 'f2',
          type: ChatMessageType.poll,
          dayLabel: 'Today',
          timeLabel: '9:30 PM',
          pollQuestion: 'Next song for the first hour?',
          pollOptions: [
            ChatPollOption(label: 'Sol de Noche', voterIds: ['f1', 'f5']),
            ChatPollOption(label: 'Escape Velocity', voterIds: ['f9']),
            ChatPollOption(label: 'Gravel Roads', voterIds: ['f3']),
          ],
        ),
        ChatMessage(
          id: 'g7',
          senderId: 'f5',
          type: ChatMessageType.song,
          dayLabel: 'Today',
          timeLabel: '9:31 PM',
          songId: 's25',
          text: 'Catch the drop at 1:02',
          echoAtSeconds: 62,
          echoEmoji: '🪩',
        ),
      ];
    }

    return [
      ChatMessage(
        id: '${chatId}_a',
        senderId: 'f2',
        type: ChatMessageType.text,
        dayLabel: 'Today',
        timeLabel: '5:50 PM',
        text: 'Up for a Pass the Aux session later?',
      ),
      ChatMessage(
        id: '${chatId}_b',
        senderId: 'me',
        type: ChatMessageType.text,
        dayLabel: 'Today',
        timeLabel: '5:52 PM',
        text: 'Always. Queueing something warm.',
        tick: EchoTickState.read,
      ),
      ChatMessage(
        id: '${chatId}_c',
        senderId: 'f3',
        type: ChatMessageType.song,
        dayLabel: 'Today',
        timeLabel: '7:55 PM',
        songId: 's18',
        text: 'Deep focus rotation',
      ),
    ];
  }

  @override
  List<ChatMusicBridgeItem> get fromChatBridges => const [
    ChatMusicBridgeItem(
      chatId: 'c1',
      senderId: 'f1',
      songId: 's11',
      note: 'Listen at 1:14',
      timeLabel: '9:40 PM',
    ),
    ChatMusicBridgeItem(
      chatId: 'c2',
      senderId: 'f5',
      songId: 's25',
      note: 'Drop at 1:02',
      timeLabel: '9:31 PM',
    ),
    ChatMusicBridgeItem(
      chatId: 'c6',
      senderId: 'f5',
      playlistId: 'p6',
      note: 'For Saturday evening',
      timeLabel: '6:40 PM',
    ),
    ChatMusicBridgeItem(
      chatId: 'c3',
      senderId: 'f2',
      songId: 's15',
      note: 'Live horns cut',
      timeLabel: '8:12 PM',
    ),
  ];

  @override
  List<FriendRequestItem> get incomingRequests => [
    FriendRequestItem(
      id: 'r1',
      name: 'Zara Quinn',
      username: 'zq.sound',
      crew: CrewIdentity.forUserId('r1'),
      mutualFriends: 4,
      matchPercent: 86,
    ),
    FriendRequestItem(
      id: 'r2',
      name: 'Dev Malhotra',
      username: 'devm',
      crew: CrewIdentity.forUserId('r2'),
      mutualFriends: 2,
      matchPercent: 73,
    ),
  ];

  @override
  List<FriendRequestItem> get sentRequests => [
    FriendRequestItem(
      id: 'r4',
      name: 'Hugo Brandt',
      username: 'hugob',
      crew: CrewIdentity.forUserId('r4'),
      mutualFriends: 3,
      matchPercent: 77,
    ),
  ];

  @override
  List<FriendRequestItem> get suggestedFriends => [
    FriendRequestItem(
      id: 'n1',
      name: 'Elise Park',
      username: 'elisep',
      crew: CrewIdentity.forUserId('n1'),
      mutualFriends: 3,
      matchPercent: 91,
    ),
    FriendRequestItem(
      id: 'n2',
      name: 'Omar Haddad',
      username: 'omarh',
      crew: CrewIdentity.forUserId('n2'),
      mutualFriends: 2,
      matchPercent: 79,
    ),
  ];

  @override
  List<FriendRequestItem> get initialBlockedUsers => [
    FriendRequestItem(
      id: 'b1',
      name: 'Rex Mercer',
      username: 'rex.m',
      crew: CrewIdentity.forUserId('b1'),
      mutualFriends: 0,
      matchPercent: 32,
    ),
  ];

  @override
  List<LiveRoomSummary> get liveNowRooms => const [
    LiveRoomSummary(
      id: 'sl2',
      title: 'Deep focus hour',
      modeLabel: 'Sync Room',
      hostId: 'f3',
      songId: 's18',
      listenerIds: ['f3', 'f6'],
      chatId: 'c8',
    ),
    LiveRoomSummary(
      id: 'sl3',
      title: 'Road trip auditions',
      modeLabel: 'Pass the Aux',
      hostId: 'f2',
      songId: 's13',
      listenerIds: ['f2', 'f4', 'f9'],
      chatId: 'c2',
    ),
  ];

  @override
  List<DailyDropEntry> get friendDailyDrops => const [
    DailyDropEntry(
      friendId: 'f1',
      songId: 's10',
      note: 'Late afternoon walk',
      droppedAtLabel: 'Today, 4:12 PM',
      withinWindow: true,
    ),
    DailyDropEntry(
      friendId: 'f2',
      songId: 's13',
      note: 'Subway commute',
      droppedAtLabel: 'Today, 4:13 PM',
      withinWindow: true,
    ),
    DailyDropEntry(
      friendId: 'f5',
      songId: 's25',
      note: 'Prepping Friday set',
      droppedAtLabel: 'Today, 4:15 PM',
      withinWindow: false,
    ),
  ];
}
