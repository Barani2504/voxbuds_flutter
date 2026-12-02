import 'package:voxbuds/features/sessions/domain/session_models.dart';

/// Backend-agnostic contract for host-authoritative RTDB live sessions +
/// Firestore room messages.
abstract interface class SessionRepository {
  /// Streams all active live rooms shown on Home and the Sessions hub.
  Stream<List<LiveSessionSnapshot>> watchActiveSessions();

  /// Streams live updates for [sessionId].
  Stream<LiveSessionSnapshot?> watchSession(String sessionId);

  /// Current authoritative session clock in milliseconds (`DateTime + offset`).
  int serverNowMs();

  /// Estimated local clock offset vs server (`.info/serverTimeOffset`).
  int get serverTimeOffsetMs;

  /// Joins [sessionId] and registers an `onDisconnect` cleanup entry for [uid].
  Future<LiveSessionSnapshot?> joinSession({
    required String sessionId,
    required String uid,
    required String name,
    required String sourceId,
    int simulatedPacketDelayMs = 0,
  });

  /// Explicitly leaves [sessionId] and migrates host if [uid] was host.
  Future<void> leaveSession({required String sessionId, required String uid});

  /// Triggers an unexpected drop (`onDisconnect` in RTDB) for [hostUid].
  Future<void> triggerHostDisconnect({
    required String sessionId,
    required String hostUid,
  });

  /// Commits authoritative playback state from the current host (or active DJ).
  Future<void> publishHostState({
    required String sessionId,
    required String actorUid,
    required SessionPlaybackState nextState,
  });

  /// Atomically claims host role when [candidateUid] detects the host dropped.
  Future<bool> attemptHostMigration({
    required String sessionId,
    required String candidateUid,
  });

  /// Rotates DJ turn in `Pass the Aux` when `serverNow >= turnEndsAt`.
  Future<void> rotateTurnIfExpired({
    required String sessionId,
    required String actorUid,
    required List<String> fallbackSongIds,
  });

  /// Toggles an upvote for [songId] in the Sync Room queue.
  Future<void> toggleVote({
    required String sessionId,
    required String songId,
    required String uid,
  });

  /// Adds [songId] to the shared session queue.
  Future<void> queueTrack({
    required String sessionId,
    required String songId,
    required String actorUid,
  });

  /// Reports measured client drift back into `/presence/{uid}/driftMs`.
  Future<void> reportDrift({
    required String sessionId,
    required String uid,
    required int driftMs,
  });

  /// Posts an ephemeral message into the room chat feed.
  Future<void> sendRoomMessage({
    required String sessionId,
    required String senderId,
    required String senderName,
    required String text,
    String? songId,
  });

  /// Creates and joins a new Pass the Aux or Sync Room session.
  Future<LiveSessionSnapshot> createSession({
    required String title,
    required SessionMode mode,
    required String hostUid,
    required String hostName,
    required String initialSongId,
    required String sourceId,
    int turnDurationMs = 90000,
  });

  /// Advances a session off an unavailable track onto the next valid track.
  Future<void> fallbackUnavailableTrack({
    required String sessionId,
    required String actorUid,
    required List<String> fallbackPool,
  });
}
