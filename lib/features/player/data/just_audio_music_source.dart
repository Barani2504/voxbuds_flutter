import 'dart:async';
import 'dart:io' show Platform;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:voxbuds/core/error/vox_error.dart';
import 'package:voxbuds/features/player/data/vox_audio_handler.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/music_source.dart';

/// Production [MusicSource] backed by `just_audio` + `audio_service` MediaSession.
///
/// Automatically falls back to deterministic in-process clock progression when
/// native audio platform channels are unavailable (such as headless widget tests).
class JustAudioMusicSource implements MusicSource {
  /// Creates a [JustAudioMusicSource].
  new({
    required this.catalog,
    this.enablePlatformAudio = true,
    this.onRemoteSkipNext,
    this.onRemoteSkipPrevious,
  });

  /// Catalog repository providing artist & album metadata for MediaSession cards.
  final CatalogRepository catalog;

  /// Whether to attempt initializing native Android `audio_service` / `just_audio`.
  final bool enablePlatformAudio;

  /// Optional callback fired from lock-screen / MediaSession Skip Next.
  final VoidCallback? onRemoteSkipNext;

  /// Optional callback fired from lock-screen / MediaSession Skip Previous.
  final VoidCallback? onRemoteSkipPrevious;

  final StreamController<MusicPlaybackSnapshot> _controller =
      StreamController<MusicPlaybackSnapshot>.broadcast();

  VoxAudioHandler? _handler;
  bool _platformReady = false;
  bool _platformAttempted = false;
  MusicPlaybackSnapshot _snapshot = MusicPlaybackSnapshot.idle;
  Timer? _clockTimer;
  DateTime? _lastTickAt;

  @override
  Stream<MusicPlaybackSnapshot> get stateStream => _controller.stream;

  @override
  MusicPlaybackSnapshot get currentState => _snapshot;

  Future<void> _ensurePlatformInitialized() async {
    final runningInFlutterTest = Platform.environment.containsKey(
      'FLUTTER_TEST',
    );
    if (!enablePlatformAudio || runningInFlutterTest || _platformAttempted) {
      return;
    }
    _platformAttempted = true;
    try {
      final handler = VoxAudioHandler(
        onSkipToNext: onRemoteSkipNext,
        onSkipToPrevious: onRemoteSkipPrevious,
        onLogicalSeek: seek,
      );
      await handler.configureAudioSession();
      _handler = await AudioService.init<VoxAudioHandler>(
        builder: () => handler,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.voxbuds.app.playback',
          androidNotificationChannelName: 'VoxBuds playback',
          androidNotificationOngoing: true,
        ),
      );
      _platformReady = true;
    } on MissingPluginException {
      _platformReady = false;
    } on PlatformException {
      _platformReady = false;
    }
  }

  @override
  Future<Result<void>> loadTrack(
    Song song, {
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    await _ensurePlatformInitialized();
    final duration = Duration(seconds: song.durationSeconds);
    final clampedPos = initialPosition > duration
        ? duration
        : initialPosition < Duration.zero
        ? Duration.zero
        : initialPosition;

    _emit(
      _snapshot.copyWith(
        trackId: song.id,
        position: clampedPos,
        duration: duration,
        playing: autoPlay,
        completed: false,
      ),
    );
    _syncClock(autoPlay);

    if (_platformReady && _handler != null) {
      try {
        final artist = catalog.artistById(song.artistId);
        final album = catalog.albumById(song.albumId);
        await _handler!.loadSong(
          song: song,
          artistName: artist.name,
          albumTitle: album.title,
          initialPosition: clampedPos,
          autoPlay: autoPlay,
        );
      } on Object catch (error) {
        return Err(
          UnexpectedVoxError('Could not load audio for ${song.title}: $error'),
        );
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> play() async {
    await _ensurePlatformInitialized();
    _emit(_snapshot.copyWith(playing: true, completed: false));
    _syncClock(true);
    if (_platformReady && _handler != null) {
      try {
        await _handler!.play();
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not resume playback: $error'));
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> pause() async {
    _emit(_snapshot.copyWith(playing: false));
    _syncClock(false);
    if (_platformReady && _handler != null) {
      try {
        await _handler!.pause();
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not pause playback: $error'));
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> seek(Duration position) async {
    final maxMs = _snapshot.duration.inMilliseconds;
    final clampedMs = position.inMilliseconds.clamp(0, maxMs);
    final clamped = Duration(milliseconds: clampedMs);
    _emit(_snapshot.copyWith(position: clamped, completed: false));
    if (_platformReady && _handler != null) {
      try {
        await _handler!.seek(clamped);
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not seek playback: $error'));
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> setSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 3.0);
    _emit(_snapshot.copyWith(speed: clamped));
    if (_platformReady && _handler != null) {
      try {
        await _handler!.setSpeed(clamped);
      } on Object catch (error) {
        return Err(
          UnexpectedVoxError('Could not update playback speed: $error'),
        );
      }
    }
    return const Ok(null);
  }

  void _syncClock(bool running) {
    _clockTimer?.cancel();
    _clockTimer = null;
    if (!running || Platform.environment.containsKey('FLUTTER_TEST')) {
      _lastTickAt = null;
      return;
    }
    _lastTickAt = DateTime.now();
    _clockTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final now = DateTime.now();
      final prev = _lastTickAt ?? now;
      _lastTickAt = now;
      final elapsedMs = (now.difference(prev).inMilliseconds * _snapshot.speed)
          .round();
      final nextMs = _snapshot.position.inMilliseconds + elapsedMs;
      final totalMs = _snapshot.duration.inMilliseconds;
      if (nextMs >= totalMs && totalMs > 0) {
        _emit(
          _snapshot.copyWith(position: _snapshot.duration, completed: true),
        );
      } else {
        final nextPos = Duration(milliseconds: nextMs);
        _emit(_snapshot.copyWith(position: nextPos, completed: false));
        _handler?.publishLogicalPosition(nextPos, playing: _snapshot.playing);
      }
    });
  }

  void _emit(MusicPlaybackSnapshot next) {
    _snapshot = next;
    if (!_controller.isClosed) {
      _controller.add(next);
    }
  }

  @override
  Future<void> dispose() async {
    _clockTimer?.cancel();
    await _handler?.disposePlayer();
    await _controller.close();
  }
}
