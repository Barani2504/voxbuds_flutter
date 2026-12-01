import 'package:flutter/foundation.dart';
import 'package:voxbuds/core/error/vox_error.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';

/// Live snapshot emitted by a [MusicSource].
@immutable
class MusicPlaybackSnapshot {
  /// Creates a [MusicPlaybackSnapshot].
  const new({
    required this.trackId,
    required this.position,
    required this.duration,
    required this.playing,
    required this.speed,
    this.completed = false,
  });

  /// Empty idle snapshot.
  static const MusicPlaybackSnapshot idle = MusicPlaybackSnapshot(
    trackId: 's1',
    position: Duration.zero,
    duration: Duration(seconds: 222),
    playing: false,
    speed: 1.0,
  );

  /// Loaded track id.
  final String trackId;

  /// Current playback offset.
  final Duration position;

  /// Track total duration.
  final Duration duration;

  /// Whether audio is currently playing.
  final bool playing;

  /// Playback speed (`0.5..3.0`, or `0.98..1.02` during drift nudge).
  final double speed;

  /// True at the moment playback reaches [duration].
  final bool completed;

  /// Normalized progress in `0.0..1.0`.
  double get progress {
    final totalMs = duration.inMilliseconds;
    if (totalMs <= 0) return 0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  /// Returns a copy with updated fields.
  MusicPlaybackSnapshot copyWith({
    String? trackId,
    Duration? position,
    Duration? duration,
    bool? playing,
    double? speed,
    bool? completed,
  }) {
    return MusicPlaybackSnapshot(
      trackId: trackId ?? this.trackId,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      playing: playing ?? this.playing,
      speed: speed ?? this.speed,
      completed: completed ?? this.completed,
    );
  }
}

/// Audio playback engine abstraction shared across solo playback and Live sessions.
abstract interface class MusicSource {
  /// Broadcast stream of playback state snapshots.
  Stream<MusicPlaybackSnapshot> get stateStream;

  /// Most recent playback snapshot.
  MusicPlaybackSnapshot get currentState;

  /// Loads [song] and prepares playback from [initialPosition].
  Future<Result<void, VoxError>> loadTrack(
    Song song, {
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  });

  /// Starts or resumes playback.
  Future<Result<void, VoxError>> play();

  /// Pauses playback.
  Future<Result<void, VoxError>> pause();

  /// Seeks to [position].
  Future<Result<void, VoxError>> seek(Duration position);

  /// Sets playback speed (supports `0.5..3.0` and `+/- 2%` drift nudges).
  Future<Result<void, VoxError>> setSpeed(double speed);

  /// Releases audio resources.
  Future<void> dispose();
}
