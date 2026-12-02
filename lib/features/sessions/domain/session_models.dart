import 'package:flutter/foundation.dart';

/// Live listening room mode stored at `/sessions/{id}/meta/mode`.
enum SessionMode {
  /// Turn-based DJ booth with server-timestamp countdowns (`turnEndsAt`).
  passTheAux('pass_the_aux', 'Pass the Aux'),

  /// Host-authoritative synchronized room with shared queue voting.
  syncRoom('sync_room', 'Sync Room');

  new(this.wireValue, this.label);

  /// Wire string persisted in Firebase RTDB.
  final String wireValue;

  /// Human-readable UI label.
  final String label;

  /// Parses wire value with [syncRoom] fallback.
  static SessionMode fromWire(String? value) {
    return value == passTheAux.wireValue ? passTheAux : syncRoom;
  }
}

/// Host-authoritative playback payload matching `/sessions/{id}/state`.
@immutable
class SessionPlaybackState {
  /// Creates a [SessionPlaybackState].
  const new({
    required this.trackId,
    required this.positionMs,
    required this.playing,
    required this.updatedAtServer,
    required this.queue,
    required this.djUid,
    required this.turnEndsAt,
    this.fallbackNote,
  });

  /// Hydrates a [SessionPlaybackState] from an RTDB snapshot map.
  factory fromMap(Map<Object?, Object?> raw) {
    final queueRaw = raw['queue'] as List<Object?>? ?? const [];
    return SessionPlaybackState(
      trackId: raw['trackId'] as String? ?? 's1',
      positionMs: (raw['positionMs'] as num?)?.toInt() ?? 0,
      playing: raw['playing'] as bool? ?? false,
      updatedAtServer: (raw['updatedAtServer'] as num?)?.toInt() ?? 0,
      queue: [for (final item in queueRaw) ?item?.toString()],
      djUid: raw['djUid'] as String? ?? '',
      turnEndsAt: (raw['turnEndsAt'] as num?)?.toInt() ?? 0,
      fallbackNote: raw['fallbackNote'] as String?,
    );
  }

  /// Active track identifier on the shared `MusicSource`.
  final String trackId;

  /// Playback position at [updatedAtServer] in milliseconds.
  final int positionMs;

  /// Whether playback is currently advancing.
  final bool playing;

  /// Server epoch timestamp (ms) when [positionMs] / [playing] was committed.
  final int updatedAtServer;

  /// Ordered queued track identifiers.
  final List<String> queue;

  /// Active DJ UID (`hostUid` in Sync Room, rotating DJ in Pass the Aux).
  final String djUid;

  /// Server epoch timestamp (ms) when the current DJ turn expires (`0` if N/A).
  final int turnEndsAt;

  /// Optional reason surfaced when a track was skipped due to unavailability.
  final String? fallbackNote;

  /// Serializes to an RTDB-compatible map.
  Map<String, Object?> toMap() => {
    'trackId': trackId,
    'positionMs': positionMs,
    'playing': playing,
    'updatedAtServer': updatedAtServer,
    'queue': queue,
    'djUid': djUid,
    'turnEndsAt': turnEndsAt,
    if (fallbackNote != null) 'fallbackNote': fallbackNote,
  };

  /// Returns an updated copy.
  SessionPlaybackState copyWith({
    String? trackId,
    int? positionMs,
    bool? playing,
    int? updatedAtServer,
    List<String>? queue,
    String? djUid,
    int? turnEndsAt,
    String? fallbackNote,
    bool clearFallbackNote = false,
  }) {
    return SessionPlaybackState(
      trackId: trackId ?? this.trackId,
      positionMs: positionMs ?? this.positionMs,
      playing: playing ?? this.playing,
      updatedAtServer: updatedAtServer ?? this.updatedAtServer,
      queue: queue ?? this.queue,
      djUid: djUid ?? this.djUid,
      turnEndsAt: turnEndsAt ?? this.turnEndsAt,
      fallbackNote: clearFallbackNote
          ? null
          : (fallbackNote ?? this.fallbackNote),
    );
  }
}

/// Connected client entry stored under `/sessions/{id}/presence/{uid}`.
@immutable
class SessionParticipant {
  /// Creates a [SessionParticipant].
  const new({
    required this.uid,
    required this.name,
    required this.joinedAtServer,
    required this.online,
    required this.sourceId,
    this.driftMs = 0,
  });

  /// Unique user identifier.
  final String uid;

  /// Display name.
  final String name;

  /// Server epoch timestamp (ms) used for deterministic host succession.
  final int joinedAtServer;

  /// Online flag (`false` or removed via RTDB `onDisconnect`).
  final bool online;

  /// Identifier of the client's `MusicSource` (must match session metadata).
  final String sourceId;

  /// Last measured drift vs authoritative session clock in milliseconds.
  final int driftMs;

  /// Returns an updated copy.
  SessionParticipant copyWith({bool? online, int? driftMs, String? sourceId}) {
    return SessionParticipant(
      uid: uid,
      name: name,
      joinedAtServer: joinedAtServer,
      online: online ?? this.online,
      sourceId: sourceId ?? this.sourceId,
      driftMs: driftMs ?? this.driftMs,
    );
  }
}

/// Ephemeral room chat message persisted to Firestore alongside the RTDB room.
@immutable
class SessionRoomMessage {
  /// Creates a [SessionRoomMessage].
  const new({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timeLabel,
    required this.createdAtServer,
    this.songId,
  });

  /// Message identifier.
  final String id;

  /// Author user ID.
  final String senderId;

  /// Author display name.
  final String senderName;

  /// Body text.
  final String text;

  /// Short display timestamp.
  final String timeLabel;

  /// Server epoch milliseconds.
  final int createdAtServer;

  /// Optional linked song ID.
  final String? songId;
}

/// Complete reactive snapshot for an active live room.
@immutable
class LiveSessionSnapshot {
  /// Creates a [LiveSessionSnapshot].
  const new({
    required this.id,
    required this.title,
    required this.mode,
    required this.hostUid,
    required this.musicSourceId,
    required this.chatId,
    required this.turnDurationMs,
    required this.state,
    required this.participants,
    required this.votes,
    required this.djPicks,
    required this.messages,
  });

  /// Canonical room ID (`sl2`, `sl3`, or generated room ID).
  final String id;

  /// Room display title.
  final String title;

  /// Live room mode (`Pass the Aux` or `Sync Room`).
  final SessionMode mode;

  /// Current authoritative host UID.
  final String hostUid;

  /// Required shared `MusicSource` identifier (e.g. `voxbuds_catalog_v1`).
  final String musicSourceId;

  /// Linked Firestore chat thread ID.
  final String chatId;

  /// Server-derived turn duration for `Pass the Aux` in milliseconds.
  final int turnDurationMs;

  /// Canonical host playback state.
  final SessionPlaybackState state;

  /// Connected participants keyed by UID.
  final Map<String, SessionParticipant> participants;

  /// Upvotes per queued song (`songId -> set of voter UIDs`).
  final Map<String, Set<String>> votes;

  /// Curated candidate picks surfaced when taking the Aux.
  final List<String> djPicks;

  /// Recent room chat messages.
  final List<SessionRoomMessage> messages;

  /// Online participants deterministically ordered by `joinedAtServer`, then `uid`.
  List<SessionParticipant> get onlineParticipants {
    final list = participants.values.where((p) => p.online).toList()
      ..sort((a, b) {
        final cmp = a.joinedAtServer.compareTo(b.joinedAtServer);
        return cmp != 0 ? cmp : a.uid.compareTo(b.uid);
      });
    return list;
  }

  /// Active host participant record, if still present.
  SessionParticipant? get hostParticipant => participants[hostUid];

  /// Active DJ participant record, if present.
  SessionParticipant? get djParticipant => participants[state.djUid];

  /// Upvote count for [songId].
  int votesFor(String songId) => votes[songId]?.length ?? 0;

  /// Returns a copy with updated fields.
  LiveSessionSnapshot copyWith({
    String? title,
    SessionMode? mode,
    String? hostUid,
    SessionPlaybackState? state,
    Map<String, SessionParticipant>? participants,
    Map<String, Set<String>>? votes,
    List<String>? djPicks,
    List<SessionRoomMessage>? messages,
  }) {
    return LiveSessionSnapshot(
      id: id,
      title: title ?? this.title,
      mode: mode ?? this.mode,
      hostUid: hostUid ?? this.hostUid,
      musicSourceId: musicSourceId,
      chatId: chatId,
      turnDurationMs: turnDurationMs,
      state: state ?? this.state,
      participants: participants ?? this.participants,
      votes: votes ?? this.votes,
      djPicks: djPicks ?? this.djPicks,
      messages: messages ?? this.messages,
    );
  }
}
