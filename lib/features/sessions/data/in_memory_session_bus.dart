import 'dart:async';
import 'dart:math' as math;

import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/sessions/domain/session_repository.dart';
import 'package:voxbuds/features/sessions/domain/session_sync_engine.dart';

/// Simulated/in-memory RTDB room broker backing [InMemorySessionRepository]
/// clients and multi-client 3-device integration tests.
///
/// Models:
/// - Single shared authoritative clock (`clockNowMs`).
/// - Per-client `.info/serverTimeOffset` skew and optional packet delay.
/// - RTDB `onDisconnect()` presence cleanup & deterministic `hostUid` migration.
class InMemorySessionBus {
  /// Creates an [InMemorySessionBus]. Production starts empty unless
  /// [seedDefaults] is passed explicitly in multi-device simulation tests.
  new({int Function()? clockNowMs, bool seedDefaults = false})
    : _clockNowMs = clockNowMs ?? _defaultClockNowMs {
    if (seedDefaults) {
      _seedDefaults();
    }
  }

  static int _defaultClockNowMs() => DateTime.now().millisecondsSinceEpoch;

  final int Function() _clockNowMs;
  final SessionSyncEngine _engine = const SessionSyncEngine();
  final Map<String, LiveSessionSnapshot> _rooms = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _msgSeq = 100;

  /// Canonical server epoch milliseconds.
  int get serverNowMs => _clockNowMs();

  /// Creates an independent client repository view with its own clock skew and
  /// network delay against this shared RTDB bus.
  InMemorySessionRepository attachClient({
    int clientClockSkewMs = 0,
    int packetDelayMs = 0,
  }) {
    return InMemorySessionRepository(
      bus: this,
      clientClockSkewMs: clientClockSkewMs,
      packetDelayMs: packetDelayMs,
    );
  }

  /// Direct synchronous read for diagnostics or tests.
  LiveSessionSnapshot? roomById(String id) => _rooms[id];

  /// All active rooms sorted stably.
  List<LiveSessionSnapshot> get activeRooms =>
      _rooms.values.toList(growable: false);

  /// Stream firing whenever any room mutates.
  Stream<void> get changes => _changes.stream;

  void _seedDefaults() {
    final now = serverNowMs;
    _rooms['sl2'] = LiveSessionSnapshot(
      id: 'sl2',
      title: 'Deep focus hour',
      mode: SessionMode.syncRoom,
      hostUid: 'f3',
      musicSourceId: 'voxbuds_catalog_v1',
      chatId: 'c8',
      turnDurationMs: 90000,
      state: SessionPlaybackState(
        trackId: 's18',
        positionMs: 42000,
        playing: true,
        updatedAtServer: now,
        queue: const ['s19', 's22', 's7'],
        djUid: 'f3',
        turnEndsAt: 0,
      ),
      participants: {
        'f3': SessionParticipant(
          uid: 'f3',
          name: 'Priya Nair',
          joinedAtServer: now - 300000,
          online: true,
          sourceId: 'voxbuds_catalog_v1',
        ),
        'f6': SessionParticipant(
          uid: 'f6',
          name: 'Sora Takahashi',
          joinedAtServer: now - 180000,
          online: true,
          sourceId: 'voxbuds_catalog_v1',
          driftMs: 14,
        ),
      },
      votes: const {
        's19': {'f3', 'f6'},
        's22': {'f6'},
      },
      djPicks: const ['s19', 's22', 's7'],
      messages: [
        SessionRoomMessage(
          id: 'rm1',
          senderId: 'f3',
          senderName: 'Priya Nair',
          text: 'Kept the synth wash steady for the sprint.',
          timeLabel: 'Just now',
          createdAtServer: now - 24000,
        ),
      ],
    );

    _rooms['sl3'] = LiveSessionSnapshot(
      id: 'sl3',
      title: 'Road trip auditions',
      mode: SessionMode.passTheAux,
      hostUid: 'f2',
      musicSourceId: 'voxbuds_catalog_v1',
      chatId: 'c2',
      turnDurationMs: 90000,
      state: SessionPlaybackState(
        trackId: 's13',
        positionMs: 28000,
        playing: true,
        updatedAtServer: now,
        queue: const ['s10', 's25', 's1'],
        djUid: 'f2',
        turnEndsAt: now + 68000,
      ),
      participants: {
        'f2': SessionParticipant(
          uid: 'f2',
          name: 'Leo Okafor',
          joinedAtServer: now - 420000,
          online: true,
          sourceId: 'voxbuds_catalog_v1',
        ),
        'f4': SessionParticipant(
          uid: 'f4',
          name: 'Mina Cho',
          joinedAtServer: now - 260000,
          online: true,
          sourceId: 'voxbuds_catalog_v1',
          driftMs: -18,
        ),
        'f9': SessionParticipant(
          uid: 'f9',
          name: 'Mateo Silva',
          joinedAtServer: now - 140000,
          online: true,
          sourceId: 'voxbuds_catalog_v1',
          driftMs: 9,
        ),
      },
      votes: const {
        's10': {'f2', 'f4'},
      },
      djPicks: const ['s10', 's16', 's29'],
      messages: [
        SessionRoomMessage(
          id: 'rm2',
          senderId: 'f2',
          senderName: 'Leo Okafor',
          text: 'You get the aux after this chorus drops.',
          timeLabel: 'Just now',
          createdAtServer: now - 15000,
        ),
      ],
    );
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Merges an incoming Supabase Realtime session snapshot into the local bus.
  void upsertRemoteRoom(LiveSessionSnapshot room) {
    _rooms[room.id] = room;
    _notify();
  }

  LiveSessionSnapshot? join({
    required String sessionId,
    required String uid,
    required String name,
    required String sourceId,
  }) {
    final room = _rooms[sessionId];
    if (room == null) return null;
    final updatedParticipants = Map<String, SessionParticipant>.from(
      room.participants,
    );
    final existing = updatedParticipants[uid];
    updatedParticipants[uid] = SessionParticipant(
      uid: uid,
      name: name,
      joinedAtServer: existing?.joinedAtServer ?? serverNowMs,
      online: true,
      sourceId: sourceId,
      driftMs: existing?.driftMs ?? 0,
    );
    final updated = room.copyWith(participants: updatedParticipants);
    _rooms[sessionId] = updated;
    _notify();
    return updated;
  }

  void leave({required String sessionId, required String uid}) {
    final room = _rooms[sessionId];
    if (room == null) return;
    final updatedParticipants = Map<String, SessionParticipant>.from(
      room.participants,
    )..remove(uid);

    var nextHost = room.hostUid;
    var nextState = room.state;
    if (nextHost == uid) {
      final candidate = _engine.selectSuccessorHostUid(
        session: room.copyWith(participants: updatedParticipants),
      );
      if (candidate != null) {
        nextHost = candidate;
        if (nextState.djUid == uid) {
          nextState = nextState.copyWith(djUid: candidate);
        }
      }
    }
    _rooms[sessionId] = room.copyWith(
      hostUid: nextHost,
      state: nextState,
      participants: updatedParticipants,
    );
    _notify();
  }

  /// Simulates RTDB `onDisconnect()` dropping [uid] without waiting for
  /// a graceful leave message, so remaining clients run host migration.
  void simulateDisconnect({required String sessionId, required String uid}) {
    final room = _rooms[sessionId];
    if (room == null) return;
    final updatedParticipants = Map<String, SessionParticipant>.from(
      room.participants,
    );
    final entry = updatedParticipants[uid];
    if (entry != null) {
      updatedParticipants[uid] = entry.copyWith(online: false);
    }
    _rooms[sessionId] = room.copyWith(participants: updatedParticipants);
    _notify();
  }

  bool migrateHost({required String sessionId, required String candidateUid}) {
    final room = _rooms[sessionId];
    if (room == null) return false;
    final currentHostOnline = room.participants[room.hostUid]?.online ?? false;
    if (currentHostOnline) return false;

    final successor = _engine.selectSuccessorHostUid(session: room);
    if (successor == null || successor != candidateUid) return false;

    var nextState = room.state;
    if (nextState.djUid == room.hostUid) {
      nextState = nextState.copyWith(
        djUid: successor,
        updatedAtServer: serverNowMs,
      );
    }
    _rooms[sessionId] = room.copyWith(hostUid: successor, state: nextState);
    _notify();
    return true;
  }

  void publishState({
    required String sessionId,
    required String actorUid,
    required SessionPlaybackState nextState,
  }) {
    final room = _rooms[sessionId];
    if (room == null) return;
    if (actorUid != room.hostUid && actorUid != room.state.djUid) return;
    _rooms[sessionId] = room.copyWith(state: nextState);
    _notify();
  }

  void rotateTurnIfExpired({
    required String sessionId,
    required String actorUid,
    required List<String> fallbackSongIds,
  }) {
    final room = _rooms[sessionId];
    if (room == null || room.mode != SessionMode.passTheAux) return;
    final now = serverNowMs;
    if (room.state.turnEndsAt > now) return;
    if (actorUid != room.hostUid && actorUid != room.state.djUid) return;

    final nextDj = _engine.selectNextDjUid(session: room) ?? room.hostUid;
    final nextQueue = List<String>.from(room.state.queue);
    var nextTrack = room.state.trackId;
    if (nextQueue.isNotEmpty) {
      nextTrack = nextQueue.removeAt(0);
    } else if (fallbackSongIds.isNotEmpty) {
      final idx =
          (fallbackSongIds.indexOf(nextTrack) + 1) % fallbackSongIds.length;
      nextTrack = fallbackSongIds[idx];
    }

    _rooms[sessionId] = room.copyWith(
      state: SessionPlaybackState(
        trackId: nextTrack,
        positionMs: 0,
        playing: true,
        updatedAtServer: now,
        queue: nextQueue,
        djUid: nextDj,
        turnEndsAt: now + math.max(15000, room.turnDurationMs),
      ),
    );
    _notify();
  }

  void toggleVote({
    required String sessionId,
    required String songId,
    required String uid,
  }) {
    final room = _rooms[sessionId];
    if (room == null) return;
    final nextVotes = {
      for (final entry in room.votes.entries)
        entry.key: Set<String>.from(entry.value),
    };
    final voters = nextVotes.putIfAbsent(songId, () => <String>{});
    if (!voters.add(uid)) {
      voters.remove(uid);
    }
    final sortedQueue = List<String>.from(room.state.queue)
      ..sort((a, b) {
        final countA = nextVotes[a]?.length ?? 0;
        final countB = nextVotes[b]?.length ?? 0;
        return countB.compareTo(countA);
      });

    _rooms[sessionId] = room.copyWith(
      votes: nextVotes,
      state: room.state.copyWith(queue: sortedQueue),
    );
    _notify();
  }

  void queueTrack({required String sessionId, required String songId}) {
    final room = _rooms[sessionId];
    if (room == null) return;
    if (room.state.queue.contains(songId)) return;
    _rooms[sessionId] = room.copyWith(
      state: room.state.copyWith(queue: [...room.state.queue, songId]),
    );
    _notify();
  }

  void reportDrift({
    required String sessionId,
    required String uid,
    required int driftMs,
  }) {
    final room = _rooms[sessionId];
    if (room == null) return;
    final participant = room.participants[uid];
    if (participant == null || participant.driftMs == driftMs) return;
    final updated = Map<String, SessionParticipant>.from(room.participants)
      ..[uid] = participant.copyWith(driftMs: driftMs);
    _rooms[sessionId] = room.copyWith(participants: updated);
    _notify();
  }

  void postMessage({
    required String sessionId,
    required String senderId,
    required String senderName,
    required String text,
    String? songId,
  }) {
    final room = _rooms[sessionId];
    if (room == null) return;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final nextMsg = SessionRoomMessage(
      id: 'rm${++_msgSeq}',
      senderId: senderId,
      senderName: senderName,
      text: trimmed,
      songId: songId,
      timeLabel: 'Now',
      createdAtServer: serverNowMs,
    );
    _rooms[sessionId] = room.copyWith(messages: [...room.messages, nextMsg]);
    _notify();
  }

  LiveSessionSnapshot createRoom({
    required String title,
    required SessionMode mode,
    required String hostUid,
    required String hostName,
    required String initialSongId,
    required String sourceId,
    required int turnDurationMs,
  }) {
    final now = serverNowMs;
    final id = 'sl_${now % 100000}';
    final created = LiveSessionSnapshot(
      id: id,
      title: title.trim().isEmpty ? 'Midnight Listening' : title.trim(),
      mode: mode,
      hostUid: hostUid,
      musicSourceId: sourceId,
      chatId: 'c2',
      turnDurationMs: turnDurationMs,
      state: SessionPlaybackState(
        trackId: initialSongId,
        positionMs: 0,
        playing: true,
        updatedAtServer: now,
        queue: const ['s10', 's13', 's18'],
        djUid: hostUid,
        turnEndsAt: mode == SessionMode.passTheAux ? now + turnDurationMs : 0,
      ),
      participants: {
        hostUid: SessionParticipant(
          uid: hostUid,
          name: hostName,
          joinedAtServer: now,
          online: true,
          sourceId: sourceId,
        ),
      },
      votes: const {},
      djPicks: const ['s10', 's16', 's25'],
      messages: [
        SessionRoomMessage(
          id: 'rm${++_msgSeq}',
          senderId: hostUid,
          senderName: hostName,
          text: 'Opened ${mode.label} room.',
          timeLabel: 'Now',
          createdAtServer: now,
        ),
      ],
    );
    _rooms[id] = created;
    _notify();
    return created;
  }

  void fallbackUnavailableTrack({
    required String sessionId,
    required String actorUid,
    required List<String> fallbackPool,
  }) {
    final room = _rooms[sessionId];
    if (room == null) return;
    if (actorUid != room.hostUid && actorUid != room.state.djUid) return;

    final nextQueue = List<String>.from(room.state.queue);
    var nextId = nextQueue.isNotEmpty ? nextQueue.removeAt(0) : null;
    nextId ??= fallbackPool.firstWhere(
      (id) => id != room.state.trackId,
      orElse: () => 's1',
    );

    _rooms[sessionId] = room.copyWith(
      state: SessionPlaybackState(
        trackId: nextId,
        positionMs: 0,
        playing: room.state.playing,
        updatedAtServer: serverNowMs,
        queue: nextQueue,
        djUid: room.state.djUid,
        turnEndsAt: room.state.turnEndsAt,
        fallbackNote: 'Previous track unavailable — switched to fallback.',
      ),
    );
    _notify();
  }

  /// Releases resources.
  Future<void> dispose() => _changes.close();
}

/// Client-scoped [SessionRepository] bound to [InMemorySessionBus].
class InMemorySessionRepository implements SessionRepository {
  /// Creates a client repository with optional clock skew and packet latency.
  new({required this.bus, this.clientClockSkewMs = 0, this.packetDelayMs = 0});

  /// Shared room broker.
  final InMemorySessionBus bus;

  /// Simulated client clock offset vs server (inverted `.info/serverTimeOffset`).
  final int clientClockSkewMs;

  /// Simulated one-way RTDB delivery delay in milliseconds.
  final int packetDelayMs;

  @override
  int get serverTimeOffsetMs => -clientClockSkewMs;

  @override
  int serverNowMs() {
    final simulatedLocalClock = bus.serverNowMs + clientClockSkewMs;
    return simulatedLocalClock + serverTimeOffsetMs;
  }

  Future<void> _delayIfNeeded() async {
    if (packetDelayMs > 0) {
      await Future<void>.delayed(Duration(milliseconds: packetDelayMs));
    }
  }

  @override
  Stream<List<LiveSessionSnapshot>> watchActiveSessions() {
    return Stream<List<LiveSessionSnapshot>>.multi((controller) {
      void emit() {
        if (!controller.isClosed) controller.add(bus.activeRooms);
      }

      emit();
      final sub = bus.changes.listen((_) async {
        await _delayIfNeeded();
        emit();
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Stream<LiveSessionSnapshot?> watchSession(String sessionId) {
    return Stream<LiveSessionSnapshot?>.multi((controller) {
      void emit() {
        if (!controller.isClosed) controller.add(bus.roomById(sessionId));
      }

      emit();
      final sub = bus.changes.listen((_) async {
        await _delayIfNeeded();
        emit();
      });
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<LiveSessionSnapshot?> joinSession({
    required String sessionId,
    required String uid,
    required String name,
    required String sourceId,
    int simulatedPacketDelayMs = 0,
  }) async {
    if (simulatedPacketDelayMs > 0 || packetDelayMs > 0) {
      await Future<void>.delayed(
        Duration(milliseconds: math.max(simulatedPacketDelayMs, packetDelayMs)),
      );
    }
    return bus.join(
      sessionId: sessionId,
      uid: uid,
      name: name,
      sourceId: sourceId,
    );
  }

  @override
  Future<void> leaveSession({
    required String sessionId,
    required String uid,
  }) async {
    await _delayIfNeeded();
    bus.leave(sessionId: sessionId, uid: uid);
  }

  @override
  Future<void> triggerHostDisconnect({
    required String sessionId,
    required String hostUid,
  }) async {
    await _delayIfNeeded();
    bus.simulateDisconnect(sessionId: sessionId, uid: hostUid);
  }

  @override
  Future<void> publishHostState({
    required String sessionId,
    required String actorUid,
    required SessionPlaybackState nextState,
  }) async {
    await _delayIfNeeded();
    bus.publishState(
      sessionId: sessionId,
      actorUid: actorUid,
      nextState: nextState,
    );
  }

  @override
  Future<bool> attemptHostMigration({
    required String sessionId,
    required String candidateUid,
  }) async {
    await _delayIfNeeded();
    return bus.migrateHost(sessionId: sessionId, candidateUid: candidateUid);
  }

  @override
  Future<void> rotateTurnIfExpired({
    required String sessionId,
    required String actorUid,
    required List<String> fallbackSongIds,
  }) async {
    await _delayIfNeeded();
    bus.rotateTurnIfExpired(
      sessionId: sessionId,
      actorUid: actorUid,
      fallbackSongIds: fallbackSongIds,
    );
  }

  @override
  Future<void> toggleVote({
    required String sessionId,
    required String songId,
    required String uid,
  }) async {
    await _delayIfNeeded();
    bus.toggleVote(sessionId: sessionId, songId: songId, uid: uid);
  }

  @override
  Future<void> queueTrack({
    required String sessionId,
    required String songId,
    required String actorUid,
  }) async {
    await _delayIfNeeded();
    bus.queueTrack(sessionId: sessionId, songId: songId);
  }

  @override
  Future<void> reportDrift({
    required String sessionId,
    required String uid,
    required int driftMs,
  }) async {
    bus.reportDrift(sessionId: sessionId, uid: uid, driftMs: driftMs);
  }

  @override
  Future<void> sendRoomMessage({
    required String sessionId,
    required String senderId,
    required String senderName,
    required String text,
    String? songId,
  }) async {
    await _delayIfNeeded();
    bus.postMessage(
      sessionId: sessionId,
      senderId: senderId,
      senderName: senderName,
      text: text,
      songId: songId,
    );
  }

  @override
  Future<LiveSessionSnapshot> createSession({
    required String title,
    required SessionMode mode,
    required String hostUid,
    required String hostName,
    required String initialSongId,
    required String sourceId,
    int turnDurationMs = 90000,
  }) async {
    await _delayIfNeeded();
    return bus.createRoom(
      title: title,
      mode: mode,
      hostUid: hostUid,
      hostName: hostName,
      initialSongId: initialSongId,
      sourceId: sourceId,
      turnDurationMs: turnDurationMs,
    );
  }

  @override
  Future<void> fallbackUnavailableTrack({
    required String sessionId,
    required String actorUid,
    required List<String> fallbackPool,
  }) async {
    await _delayIfNeeded();
    bus.fallbackUnavailableTrack(
      sessionId: sessionId,
      actorUid: actorUid,
      fallbackPool: fallbackPool,
    );
  }
}
