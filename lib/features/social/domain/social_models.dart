import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';

/// Invite code helpers (8 chars from unambiguous alphabet, expiring).
abstract final class InviteCodeCodec {
  /// Excludes `0`, `O`, `1`, `I`, `L` to prevent visual transcription mistakes.
  static const String alphabet = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

  /// Standard code length enforced by server/rules.
  static const int length = 8;

  /// Normalizes user-entered codes by stripping whitespace and uppercasing.
  static String normalize(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), '').toUpperCase();

  /// Returns `true` when [raw] is an 8-char code using [alphabet].
  static bool isValidFormat(String raw) {
    final code = normalize(raw);
    if (code.length != length) return false;
    for (var i = 0; i < code.length; i++) {
      if (!alphabet.contains(code[i])) return false;
    }
    return true;
  }

  /// Deterministically generates an 8-char unambiguous code for a user seed.
  static String deterministicFor(String seed, {int rotation = 0}) {
    final chars = <String>[];
    var acc = seed.codeUnits.fold<int>(
      17 + rotation * 97,
      (a, b) => a * 31 + b,
    );
    for (var i = 0; i < length; i++) {
      acc = (acc * 1103515245 + 12345) & 0x7fffffff;
      chars.add(alphabet[acc % alphabet.length]);
    }
    return chars.join();
  }
}

/// Thread category.
enum ChatKind { dm, group }

/// Auto-delete TTL setting stored per thread (`Disappearing messages`).
enum DisappearingPolicy {
  off('Off'),
  hours24('24 hours'),
  days7('7 days'),
  days90('90 days');

  new(this.label);

  /// User-facing sentence-case label.
  final String label;
}

/// Payload type inside a chat message.
enum ChatMessageType {
  text,
  song,
  track,
  playlist,
  voice,
  poll,
  event,
  viewOnce,
  link,
}

/// Summary of a chat thread shown on the Chats tab.
@immutable
class ChatThread {
  /// Creates a [ChatThread].
  const new({
    required this.id,
    required this.kind,
    required this.title,
    required this.crew,
    required this.previewText,
    required this.timeLabel,
    required this.unreadCount,
    this.friendId,
    this.memberIds = const [],
    this.pinned = false,
    this.muted = false,
    this.archived = false,
    this.favorite = false,
    this.isLive = false,
    this.isTyping = false,
    this.lastTick,
    this.disappearing = DisappearingPolicy.off,
  });

  final String id;
  final ChatKind kind;
  final String title;
  final CrewIdentity crew;
  final String previewText;
  final String timeLabel;
  final int unreadCount;
  final String? friendId;
  final List<String> memberIds;
  final bool pinned;
  final bool muted;
  final bool archived;
  final bool favorite;
  final bool isLive;
  final bool isTyping;
  final EchoTickState? lastTick;
  final DisappearingPolicy disappearing;

  /// Returns a copy with updated fields.
  ChatThread copyWith({
    String? previewText,
    String? timeLabel,
    int? unreadCount,
    bool? pinned,
    bool? muted,
    bool? archived,
    bool? favorite,
    DisappearingPolicy? disappearing,
  }) {
    return ChatThread(
      id: id,
      kind: kind,
      title: title,
      crew: crew,
      previewText: previewText ?? this.previewText,
      timeLabel: timeLabel ?? this.timeLabel,
      unreadCount: unreadCount ?? this.unreadCount,
      friendId: friendId,
      memberIds: memberIds,
      pinned: pinned ?? this.pinned,
      muted: muted ?? this.muted,
      archived: archived ?? this.archived,
      favorite: favorite ?? this.favorite,
      isLive: isLive,
      isTyping: isTyping,
      lastTick: lastTick,
      disappearing: disappearing ?? this.disappearing,
    );
  }
}

/// Poll option inside a chat message.
@immutable
class ChatPollOption {
  const new({required this.label, required this.voterIds});

  final String label;
  final List<String> voterIds;
}

/// Message item inside a DM or group conversation.
@immutable
class ChatMessage {
  const new({
    required this.id,
    required this.senderId,
    required this.type,
    required this.dayLabel,
    required this.timeLabel,
    this.text,
    this.songId,
    this.playlistId,
    this.replyToId,
    this.voiceDurationSeconds,
    this.transcript,
    this.echoAtSeconds,
    this.echoEmoji,
    this.pollQuestion,
    this.pollOptions = const [],
    this.eventTitle,
    this.eventWhen,
    this.eventGoingIds = const [],
    this.linkHost,
    this.linkTitle,
    this.reactions = const [],
    this.tick,
    this.pinned = false,
    this.starred = false,
    this.edited = false,
    this.viewOnceOpened = false,
  });

  final String id;
  final String senderId;
  final ChatMessageType type;
  final String dayLabel;
  final String timeLabel;
  final String? text;
  final String? songId;
  final String? playlistId;
  final String? replyToId;
  final int? voiceDurationSeconds;
  final String? transcript;
  final int? echoAtSeconds;
  final String? echoEmoji;
  final String? pollQuestion;
  final List<ChatPollOption> pollOptions;
  final String? eventTitle;
  final String? eventWhen;
  final List<String> eventGoingIds;
  final String? linkHost;
  final String? linkTitle;
  final List<String> reactions;
  final EchoTickState? tick;
  final bool pinned;
  final bool starred;
  final bool edited;
  final bool viewOnceOpened;

  /// Returns a copy with updated fields.
  ChatMessage copyWith({
    String? text,
    List<String>? reactions,
    EchoTickState? tick,
    bool? pinned,
    bool? starred,
    bool? edited,
    bool? viewOnceOpened,
    List<ChatPollOption>? pollOptions,
  }) {
    return ChatMessage(
      id: id,
      senderId: senderId,
      type: type,
      dayLabel: dayLabel,
      timeLabel: timeLabel,
      text: text ?? this.text,
      songId: songId,
      playlistId: playlistId,
      replyToId: replyToId,
      voiceDurationSeconds: voiceDurationSeconds,
      transcript: transcript,
      echoAtSeconds: echoAtSeconds,
      echoEmoji: echoEmoji,
      pollQuestion: pollQuestion,
      pollOptions: pollOptions ?? this.pollOptions,
      eventTitle: eventTitle,
      eventWhen: eventWhen,
      eventGoingIds: eventGoingIds,
      linkHost: linkHost,
      linkTitle: linkTitle,
      reactions: reactions ?? this.reactions,
      tick: tick ?? this.tick,
      pinned: pinned ?? this.pinned,
      starred: starred ?? this.starred,
      edited: edited ?? this.edited,
      viewOnceOpened: viewOnceOpened ?? this.viewOnceOpened,
    );
  }
}

/// Bridge item surfaced on Home (`From your chats`).
@immutable
class ChatMusicBridgeItem {
  const new({
    required this.chatId,
    required this.senderId,
    required this.note,
    required this.timeLabel,
    this.songId,
    this.playlistId,
  });

  final String chatId;
  final String senderId;
  final String note;
  final String timeLabel;
  final String? songId;
  final String? playlistId;
}

/// Pending friend request item.
@immutable
class FriendRequestItem {
  const new({
    required this.id,
    required this.name,
    required this.username,
    required this.crew,
    required this.mutualFriends,
    required this.matchPercent,
  });

  final String id;
  final String name;
  final String username;
  final CrewIdentity crew;
  final int mutualFriends;
  final int matchPercent;
}

/// Active live session summary shown on Home (`Live now`) and Sessions Hub.
@immutable
class LiveRoomSummary {
  const new({
    required this.id,
    required this.title,
    required this.modeLabel,
    required this.hostId,
    required this.songId,
    required this.listenerIds,
    required this.chatId,
  });

  final String id;
  final String title;
  final String modeLabel;
  final String hostId;
  final String songId;
  final List<String> listenerIds;
  final String chatId;
}

/// Friend Daily Drop entry (locked behind user posting their own Daily Drop).
@immutable
class DailyDropEntry {
  const new({
    required this.friendId,
    required this.songId,
    required this.note,
    required this.droppedAtLabel,
    required this.withinWindow,
  });

  final String friendId;
  final String songId;
  final String note;
  final String droppedAtLabel;
  final bool withinWindow;
}
