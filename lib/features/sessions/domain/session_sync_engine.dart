import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:voxbuds/features/player/domain/music_source.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';

/// Action prescribed by [SessionSyncEngine.evaluateSync] to align a client.
enum SyncActionKind {
  /// Local drift is within deadband (`<= 20 ms`); play at nominal `1.0x`.
  inSync,

  /// Local drift is `21..250 ms`; nudge playback speed by at most `+/- 2%`.
  nudgeSpeed,

  /// Drift exceeds `250 ms` (or track/playing state changed); seek immediately.
  hardSeek,

  /// Client uses a different `MusicSource` than the room (`pauseSourceMismatch`).
  pauseSourceMismatch,

  /// Track is missing or unavailable on this client (`trackUnavailable`).
  trackUnavailable,
}

/// Output of one synchronization evaluation tick.
@immutable
class SyncDecision {
  /// Creates a [SyncDecision].
  const new({
    required this.kind,
    required this.targetPositionMs,
    required this.driftMs,
    required this.recommendedSpeed,
    this.reason,
  });

  /// Prescribed corrective action.
  final SyncActionKind kind;

  /// Target authoritative track offset in milliseconds.
  final int targetPositionMs;

  /// Signed drift `targetPositionMs - localPositionMs` (positive = behind host).
  final int driftMs;

  /// Playback rate (`0.98..1.02`) when [kind] is [SyncActionKind.nudgeSpeed].
  final double recommendedSpeed;

  /// Human-readable status explanation for mismatch or fallback states.
  final String? reason;
}

/// Pure synchronization engine implementing VoxBuds's RTDB clock, drift, and
/// Pass the Aux server-timestamp algorithms.
class SessionSyncEngine {
  /// Creates a [SessionSyncEngine].
  const new();

  /// Drift above this threshold forces an immediate `seek()`.
  static const int hardSeekThresholdMs = 250;

  /// Drift at or below this threshold needs no speed adjustment.
  static const int deadbandMs = 20;

  /// Maximum micro-nudge fraction (`+/- 2%` = `0.98..1.02`).
  static const double maxSpeedNudgeFraction = 0.02;

  /// Computes authoritative target playback position in milliseconds:
  /// `positionMs + (serverNow - updatedAtServer)` while playing.
  int computeTargetPositionMs({
    required SessionPlaybackState state,
    required int serverNowMs,
    required int trackDurationMs,
  }) {
    final safeDuration = math.max(1000, trackDurationMs);
    if (!state.playing) {
      return state.positionMs.clamp(0, safeDuration);
    }
    final elapsedMs = math.max(0, serverNowMs - state.updatedAtServer);
    return (state.positionMs + elapsedMs).clamp(0, safeDuration);
  }

  /// Evaluates drift against [localPlayback] and returns the exact corrective
  /// step (`>250ms` seek, `<=250ms` `+/-2%` speed nudge, or deadband `1.0x`).
  SyncDecision evaluateSync({
    required LiveSessionSnapshot session,
    required MusicPlaybackSnapshot localPlayback,
    required String localSourceId,
    required int serverNowMs,
    required int trackDurationMs,
    required bool trackAvailable,
  }) {
    final targetMs = computeTargetPositionMs(
      state: session.state,
      serverNowMs: serverNowMs,
      trackDurationMs: trackDurationMs,
    );

    if (localSourceId != session.musicSourceId) {
      return SyncDecision(
        kind: SyncActionKind.pauseSourceMismatch,
        targetPositionMs: targetMs,
        driftMs: 0,
        recommendedSpeed: 1,
        reason:
            'Same MusicSource required (${session.musicSourceId}). Local playback paused.',
      );
    }

    if (!trackAvailable) {
      return SyncDecision(
        kind: SyncActionKind.trackUnavailable,
        targetPositionMs: targetMs,
        driftMs: 0,
        recommendedSpeed: 1,
        reason: 'Track unavailable in catalog; advancing to fallback track.',
      );
    }

    final localMs = localPlayback.position.inMilliseconds;
    final driftMs = targetMs - localMs;
    final absDrift = driftMs.abs();

    if (localPlayback.trackId != session.state.trackId ||
        localPlayback.playing != session.state.playing ||
        absDrift > hardSeekThresholdMs) {
      return SyncDecision(
        kind: SyncActionKind.hardSeek,
        targetPositionMs: targetMs,
        driftMs: driftMs,
        recommendedSpeed: 1,
      );
    }

    if (!session.state.playing || absDrift <= deadbandMs) {
      return SyncDecision(
        kind: SyncActionKind.inSync,
        targetPositionMs: targetMs,
        driftMs: driftMs,
        recommendedSpeed: 1,
      );
    }

    // Proportional nudge bounded strictly to +/- 2% (0.98..1.02).
    final rawNudge = (driftMs / hardSeekThresholdMs) * maxSpeedNudgeFraction;
    final clampedNudge = rawNudge.clamp(
      -maxSpeedNudgeFraction,
      maxSpeedNudgeFraction,
    );
    final speed = double.parse((1.0 + clampedNudge).toStringAsFixed(4));
    return SyncDecision(
      kind: SyncActionKind.nudgeSpeed,
      targetPositionMs: targetMs,
      driftMs: driftMs,
      recommendedSpeed: speed,
    );
  }

  /// Remaining milliseconds in the active Pass the Aux turn (`>= 0`).
  int remainingTurnMs({
    required LiveSessionSnapshot session,
    required int serverNowMs,
  }) {
    if (session.mode != SessionMode.passTheAux ||
        session.state.turnEndsAt <= 0) {
      return 0;
    }
    return math.max(0, session.state.turnEndsAt - serverNowMs);
  }

  /// Deterministically picks the next host when `hostUid` goes offline.
  String? selectSuccessorHostUid({required LiveSessionSnapshot session}) {
    final online = session.onlineParticipants;
    if (online.isEmpty) return null;
    if (online.any((p) => p.uid == session.hostUid)) {
      return session.hostUid;
    }
    return online.first.uid;
  }

  /// Round-robins to the next DJ UID in `onlineParticipants`.
  String? selectNextDjUid({required LiveSessionSnapshot session}) {
    final online = session.onlineParticipants;
    if (online.isEmpty) return null;
    final idx = online.indexWhere((p) => p.uid == session.state.djUid);
    if (idx < 0 || idx + 1 >= online.length) {
      return online.first.uid;
    }
    return online[idx + 1].uid;
  }
}
