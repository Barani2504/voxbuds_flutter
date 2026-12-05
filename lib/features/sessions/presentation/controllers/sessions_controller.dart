import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/sessions/data/in_memory_session_bus.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/sessions/domain/session_repository.dart';
import 'package:voxbuds/features/sessions/domain/session_sync_engine.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

/// Shared live-session bus provider (swappable with Firebase RTDB in prod).
final sessionBusProvider = Provider<InMemorySessionBus>((ref) {
  final bus = InMemorySessionBus();
  ref.onDispose(() => unawaited(bus.dispose()));
  return bus;
});

/// Active client [SessionRepository] provider.
final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return ref.watch(sessionBusProvider).attachClient();
});

/// Pure drift & turn engine provider.
final sessionSyncEngineProvider = Provider<SessionSyncEngine>(
  (ref) => const SessionSyncEngine(),
);

/// Active rooms list stream surfaced on Home & Sessions Hub.
final activeSessionsProvider = StreamProvider<List<LiveSessionSnapshot>>((ref) {
  return ref.watch(sessionRepositoryProvider).watchActiveSessions();
});

/// Client-side state for the room currently entered in `VoxRoomScreen`.
@immutable
class ActiveRoomViewState {
  /// Creates an [ActiveRoomViewState].
  const new({
    required this.rooms,
    this.joinedSessionId,
    this.activeSession,
    this.lastDecision,
    this.appliedSpeed = 1,
    this.localSourceId = 'voxbuds_catalog_v1',
    this.reconnecting = false,
    this.bannerMessage,
  });

  /// All visible active rooms.
  final List<LiveSessionSnapshot> rooms;

  /// Joined session identifier, or `null` when browsing the Sessions hub.
  final String? joinedSessionId;

  /// Live snapshot of the currently joined room.
  final LiveSessionSnapshot? activeSession;

  /// Latest sync decision applied to local `MusicSource`.
  final SyncDecision? lastDecision;

  /// Active playback rate (`0.98..1.02` during drift correction, else `1.0`).
  final double appliedSpeed;

  /// Client's `MusicSource` identifier used for same-source validation.
  final String localSourceId;

  /// True while recovering from a packet stall or temporary disconnect.
  final bool reconnecting;

  /// Optional status banner (fallback track, host migration, source mismatch).
  final String? bannerMessage;

  /// Returns an updated copy.
  ActiveRoomViewState copyWith({
    List<LiveSessionSnapshot>? rooms,
    String? joinedSessionId,
    bool clearJoinedSession = false,
    LiveSessionSnapshot? activeSession,
    bool clearActiveSession = false,
    SyncDecision? lastDecision,
    double? appliedSpeed,
    String? localSourceId,
    bool? reconnecting,
    String? bannerMessage,
    bool clearBanner = false,
  }) {
    return ActiveRoomViewState(
      rooms: rooms ?? this.rooms,
      joinedSessionId: clearJoinedSession
          ? null
          : (joinedSessionId ?? this.joinedSessionId),
      activeSession: clearActiveSession
          ? null
          : (activeSession ?? this.activeSession),
      lastDecision: lastDecision ?? this.lastDecision,
      appliedSpeed: appliedSpeed ?? this.appliedSpeed,
      localSourceId: localSourceId ?? this.localSourceId,
      reconnecting: reconnecting ?? this.reconnecting,
      bannerMessage: clearBanner ? null : (bannerMessage ?? this.bannerMessage),
    );
  }
}

/// Coordinates joining rooms, applying RTDB host playback sync (`>250ms` seek,
/// `<=250ms` `+/-2%` speed nudge), host migration, and Pass the Aux turns.
final sessionsControllerProvider =
    NotifierProvider<SessionsController, ActiveRoomViewState>(
      SessionsController.new,
    );

/// Riverpod notifier managing live session sync and host controls.
class SessionsController extends Notifier<ActiveRoomViewState> {
  StreamSubscription<LiveSessionSnapshot?>? _roomSub;
  StreamSubscription<List<LiveSessionSnapshot>>? _listSub;
  RealtimeChannel? _rtChannel;
  Timer? _syncLoop;

  @override
  ActiveRoomViewState build() {
    ref.watch(userProfileControllerProvider.select((p) => p.id));
    final repo = ref.read(sessionRepositoryProvider);
    final backend = ref.read(supabaseBackendProvider);

    unawaited(_listSub?.cancel());
    _listSub = repo.watchActiveSessions().listen((rooms) {
      state = state.copyWith(rooms: rooms);
    });
    if (!isFlutterTestEnv) {
      unawaited(_hydrateAndSubscribeSessions());
    }

    ref.onDispose(() {
      unawaited(_listSub?.cancel());
      unawaited(_roomSub?.cancel());
      unawaited(backend.removeChannel(_rtChannel));
      _rtChannel = null;
      _syncLoop?.cancel();
    });

    return ActiveRoomViewState(rooms: ref.read(sessionBusProvider).activeRooms);
  }

  Future<void> _hydrateAndSubscribeSessions() async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;
    final bus = ref.read(sessionBusProvider);
    final remote = await backend.fetchLiveSessions();
    if (!ref.mounted) return;
    if (remote != null) {
      remote.forEach(bus.upsertRemoteRoom);
    }
    _rtChannel ??= backend.subscribeToLiveSessions((room) {
      if (!ref.mounted) return;
      if (state.joinedSessionId == room.id &&
          (room.hostUid == 'me' || room.state.djUid == 'me')) {
        return;
      }
      bus.upsertRemoteRoom(room);
    });
  }

  /// Joins [sessionId], wires `.info/serverTimeOffset` sync, and starts tick loop.
  Future<void> joinRoom(String sessionId, {bool startSyncTimer = true}) async {
    final repo = ref.read(sessionRepositoryProvider);
    final profile = ref.read(userProfileControllerProvider);

    await _roomSub?.cancel();
    _syncLoop?.cancel();

    final joined = await repo.joinSession(
      sessionId: sessionId,
      uid: 'me',
      name: profile.displayName,
      sourceId: state.localSourceId,
    );
    if (joined == null) return;

    state = state.copyWith(
      joinedSessionId: sessionId,
      activeSession: joined,
      clearBanner: true,
    );

    await _applySyncSnapshot(joined);

    _roomSub = repo.watchSession(sessionId).listen((snapshot) {
      if (snapshot == null) return;
      final previousHost = state.activeSession?.hostUid;
      final hostOnline =
          snapshot.participants[snapshot.hostUid]?.online ?? false;
      var banner = state.bannerMessage;

      if (previousHost != null && snapshot.hostUid != previousHost) {
        final nextHostName = snapshot.hostParticipant?.name ?? snapshot.hostUid;
        banner = 'Host migrated cleanly to $nextHostName';
      } else if (snapshot.state.fallbackNote != null) {
        banner = snapshot.state.fallbackNote;
      }

      state = state.copyWith(activeSession: snapshot, bannerMessage: banner);
      unawaited(ref.read(supabaseBackendProvider).syncLiveSession(snapshot));

      if (!hostOnline) {
        final successor = ref
            .read(sessionSyncEngineProvider)
            .selectSuccessorHostUid(session: snapshot);
        if (successor == 'me') {
          unawaited(
            repo.attemptHostMigration(
              sessionId: snapshot.id,
              candidateUid: 'me',
            ),
          );
        }
      }

      unawaited(_applySyncSnapshot(snapshot));
    });

    if (startSyncTimer && !isFlutterTestEnv) {
      _syncLoop = Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => unawaited(runSyncTick()),
      );
    }
  }

  /// Creates and enters a fresh Pass the Aux or Sync Room session.
  Future<LiveSessionSnapshot> createAndJoinRoom({
    required String title,
    required SessionMode mode,
  }) async {
    final repo = ref.read(sessionRepositoryProvider);
    final profile = ref.read(userProfileControllerProvider);
    final currentSongId =
        ref.read(playerControllerProvider).currentSong?.id ?? '';
    final room = await repo.createSession(
      title: title,
      mode: mode,
      hostUid: 'me',
      hostName: profile.displayName,
      initialSongId: currentSongId,
      sourceId: state.localSourceId,
    );
    await joinRoom(room.id);
    unawaited(
      ref.read(supabaseBackendProvider).syncLiveSession(room, force: true),
    );
    return room;
  }

  /// Leaves the current session cleanly.
  Future<void> leaveCurrentRoom() async {
    final roomId = state.joinedSessionId;
    await _roomSub?.cancel();
    _roomSub = null;
    _syncLoop?.cancel();
    _syncLoop = null;
    if (roomId != null) {
      await ref
          .read(sessionRepositoryProvider)
          .leaveSession(sessionId: roomId, uid: 'me');
    }
    await ref.read(musicSourceProvider).setSpeed(1);
    state = state.copyWith(
      clearJoinedSession: true,
      clearActiveSession: true,
      appliedSpeed: 1,
      clearBanner: true,
    );
  }

  /// Evaluates drift and Pass the Aux turn rotation once.
  Future<void> runSyncTick() async {
    final session = state.activeSession;
    if (session == null) return;
    final repo = ref.read(sessionRepositoryProvider);
    final engine = ref.read(sessionSyncEngineProvider);
    final nowMs = repo.serverNowMs();

    if (session.mode == SessionMode.passTheAux &&
        engine.remainingTurnMs(session: session, serverNowMs: nowMs) == 0 &&
        (session.hostUid == 'me' || session.state.djUid == 'me')) {
      final catalog = ref.read(catalogRepositoryProvider);
      await repo.rotateTurnIfExpired(
        sessionId: session.id,
        actorUid: 'me',
        fallbackSongIds: [for (final s in catalog.songs) s.id],
      );
    }

    await _applySyncSnapshot(session);
  }

  Future<void> _applySyncSnapshot(LiveSessionSnapshot session) async {
    final repo = ref.read(sessionRepositoryProvider);
    final engine = ref.read(sessionSyncEngineProvider);
    final catalog = ref.read(catalogRepositoryProvider);
    final source = ref.read(musicSourceProvider);
    final playerCtrl = ref.read(playerControllerProvider.notifier);

    final trackKnown = catalog.songs.any((s) => s.id == session.state.trackId);
    final song = catalog.songById(session.state.trackId);
    final decision = engine.evaluateSync(
      session: session,
      localPlayback: source.currentState,
      localSourceId: state.localSourceId,
      serverNowMs: repo.serverNowMs(),
      trackDurationMs: song.durationSeconds * 1000,
      trackAvailable: trackKnown,
    );

    switch (decision.kind) {
      case SyncActionKind.pauseSourceMismatch:
        await source.pause();
        state = state.copyWith(
          lastDecision: decision,
          appliedSpeed: 1,
          bannerMessage: decision.reason,
        );
      case SyncActionKind.trackUnavailable:
        state = state.copyWith(
          lastDecision: decision,
          bannerMessage: decision.reason,
        );
        if (session.hostUid == 'me' || session.state.djUid == 'me') {
          await repo.fallbackUnavailableTrack(
            sessionId: session.id,
            actorUid: 'me',
            fallbackPool: [for (final s in catalog.songs) s.id],
          );
        }
      case SyncActionKind.hardSeek:
        if (source.currentState.trackId != song.id) {
          await playerCtrl.playSong(song, contextName: session.title);
        }
        await source.seek(Duration(milliseconds: decision.targetPositionMs));
        if (session.state.playing && !source.currentState.playing) {
          await source.play();
        } else if (!session.state.playing && source.currentState.playing) {
          await source.pause();
        }
        await source.setSpeed(1);
        state = state.copyWith(lastDecision: decision, appliedSpeed: 1);
      case SyncActionKind.nudgeSpeed:
        await source.setSpeed(decision.recommendedSpeed);
        state = state.copyWith(
          lastDecision: decision,
          appliedSpeed: decision.recommendedSpeed,
        );
      case SyncActionKind.inSync:
        if ((state.appliedSpeed - 1.0).abs() > 0.001) {
          await source.setSpeed(1);
        }
        state = state.copyWith(lastDecision: decision, appliedSpeed: 1);
    }

    await repo.reportDrift(
      sessionId: session.id,
      uid: 'me',
      driftMs: decision.driftMs,
    );
  }

  /// Toggles authoritative playback (host or active DJ only).
  Future<void> toggleHostPlayPause() async {
    final session = state.activeSession;
    if (session == null) return;
    if (session.hostUid != 'me' && session.state.djUid != 'me') return;
    final repo = ref.read(sessionRepositoryProvider);
    final engine = ref.read(sessionSyncEngineProvider);
    final song = ref
        .read(catalogRepositoryProvider)
        .songById(session.state.trackId);
    final nowMs = repo.serverNowMs();
    final currentPos = engine.computeTargetPositionMs(
      state: session.state,
      serverNowMs: nowMs,
      trackDurationMs: song.durationSeconds * 1000,
    );
    await repo.publishHostState(
      sessionId: session.id,
      actorUid: 'me',
      nextState: session.state.copyWith(
        positionMs: currentPos,
        playing: !session.state.playing,
        updatedAtServer: nowMs,
        clearFallbackNote: true,
      ),
    );
  }

  /// Advances room playback to [songId] (or next queued track when omitted).
  Future<void> hostPlayTrack([String? songId]) async {
    final session = state.activeSession;
    if (session == null) return;
    if (session.hostUid != 'me' && session.state.djUid != 'me') return;
    final repo = ref.read(sessionRepositoryProvider);
    final nowMs = repo.serverNowMs();
    final nextQueue = List<String>.from(session.state.queue);
    var nextTrack = songId;
    if (nextTrack == null) {
      if (nextQueue.isNotEmpty) {
        nextTrack = nextQueue.removeAt(0);
      } else {
        final songs = ref.read(catalogRepositoryProvider).songs;
        final idx =
            (songs.indexWhere((s) => s.id == session.state.trackId) + 1) %
            songs.length;
        nextTrack = songs[idx].id;
      }
    } else {
      nextQueue.remove(nextTrack);
    }
    await repo.publishHostState(
      sessionId: session.id,
      actorUid: 'me',
      nextState: session.state.copyWith(
        trackId: nextTrack,
        positionMs: 0,
        playing: true,
        updatedAtServer: nowMs,
        queue: nextQueue,
        clearFallbackNote: true,
      ),
    );
  }

  /// Passes the Aux immediately to the next connected listener.
  Future<void> passAuxNow() async {
    final session = state.activeSession;
    if (session == null || session.mode != SessionMode.passTheAux) return;
    final repo = ref.read(sessionRepositoryProvider);
    final engine = ref.read(sessionSyncEngineProvider);
    final nextDj = engine.selectNextDjUid(session: session) ?? session.hostUid;
    final nowMs = repo.serverNowMs();
    await repo.publishHostState(
      sessionId: session.id,
      actorUid: session.hostUid == 'me' ? 'me' : session.state.djUid,
      nextState: session.state.copyWith(
        djUid: nextDj,
        updatedAtServer: nowMs,
        turnEndsAt: nowMs + session.turnDurationMs,
      ),
    );
  }

  /// Claims host controls locally for demoing Host Drop / Migration or toggling.
  Future<void> claimHostForDemo() async {
    final session = state.activeSession;
    if (session == null) return;
    final repo = ref.read(sessionRepositoryProvider);
    await repo.triggerHostDisconnect(
      sessionId: session.id,
      hostUid: session.hostUid,
    );
    await repo.attemptHostMigration(sessionId: session.id, candidateUid: 'me');
  }

  /// Upvotes or unvotes a track in Sync Room.
  Future<void> toggleVote(String songId) async {
    final session = state.activeSession;
    if (session == null) return;
    await ref
        .read(sessionRepositoryProvider)
        .toggleVote(sessionId: session.id, songId: songId, uid: 'me');
  }

  /// Queues [songId] into the live room.
  Future<void> queueTrack(String songId) async {
    final session = state.activeSession;
    if (session == null) return;
    await ref
        .read(sessionRepositoryProvider)
        .queueTrack(sessionId: session.id, songId: songId, actorUid: 'me');
  }

  /// Sends a chat line or reaction message into the active room feed.
  Future<void> sendRoomMessage(String text, {String? songId}) async {
    final session = state.activeSession;
    if (session == null) return;
    final name = ref.read(userProfileControllerProvider).displayName;
    await ref
        .read(sessionRepositoryProvider)
        .sendRoomMessage(
          sessionId: session.id,
          senderId: 'me',
          senderName: name,
          text: text,
          songId: songId,
        );
  }

  /// Switches local `MusicSource` ID to verify shared-source guard behavior.
  void setLocalSourceId(String sourceId) {
    state = state.copyWith(localSourceId: sourceId);
    final active = state.activeSession;
    if (active != null) {
      unawaited(_applySyncSnapshot(active));
    }
  }
}
