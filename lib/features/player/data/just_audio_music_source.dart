import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/error/vox_error.dart';
import 'package:voxbuds/features/player/data/vox_audio_handler.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/music_source.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart' as yt;

/// Production [MusicSource] backed by `youtube_player_iframe` + OS `audio_service`
/// foreground media notifications across Android, iOS, and Web.
///
/// A minimal 1x1 hidden `YoutubePlayer` backed by [iframeController] is mounted
/// at the root of `VoxBudsApp` inside `VoxMotionObserver` so the WebView/iframe
/// pipeline stays alive across route transitions, while [VoxAudioHandler]
/// maintains the Android foreground service and iOS/Android audio session.
class YoutubeMusicSource implements MusicSource {
  /// Creates a [YoutubeMusicSource].
  new({
    required this.catalog,
    this.enablePlatformAudio = true,
    this.onRemoteSkipNext,
    this.onRemoteSkipPrevious,
  }) {
    if (enablePlatformAudio && !isFlutterTestEnv) {
      _initIframeController();
    }
  }

  /// Catalog repository providing artist & album metadata for MediaSession cards.
  final CatalogRepository catalog;

  /// Whether to initialize native `youtube_player_iframe` & `audio_service`.
  final bool enablePlatformAudio;

  /// Optional callback fired from lock-screen / MediaSession Skip Next.
  VoidCallback? onRemoteSkipNext;

  /// Optional callback fired from lock-screen / MediaSession Skip Previous.
  VoidCallback? onRemoteSkipPrevious;

  final StreamController<MusicPlaybackSnapshot> _controller =
      StreamController<MusicPlaybackSnapshot>.broadcast();

  yt.YoutubePlayerController? _iframeController;
  StreamSubscription<yt.YoutubePlayerValue>? _ytValueSub;
  StreamSubscription<yt.YoutubeVideoState>? _ytVideoStateSub;
  VoxAudioHandler? _handler;
  bool _platformReady = false;
  bool _platformAttempted = false;
  MusicPlaybackSnapshot _snapshot = MusicPlaybackSnapshot.idle;
  Timer? _clockTimer;
  DateTime? _lastTickAt;

  /// Exposes the underlying YouTube IFrame controller for the root 1x1 host.
  /// Returns `null` in headless tests or when platform playback is disabled.
  yt.YoutubePlayerController? get iframeController => _iframeController;

  @override
  Stream<MusicPlaybackSnapshot> get stateStream => _controller.stream;

  @override
  MusicPlaybackSnapshot get currentState => _snapshot;

  void _initIframeController() {
    try {
      final controller = yt.YoutubePlayerController(
        params: const yt.YoutubePlayerParams(
          showControls: false,
          enableKeyboard: false,
        ),
      );
      _iframeController = controller;
      _ytValueSub = controller.stream.listen(_onYoutubeValue);
      _ytVideoStateSub = controller.videoStateStream.listen(_onYoutubeVideoState);
    } on Object {
      _iframeController = null;
    }
  }

  void _onYoutubeValue(yt.YoutubePlayerValue value) {
    final ytDuration = value.metaData.duration;
    final resolvedDuration =
        ytDuration > Duration.zero ? ytDuration : _snapshot.duration;
    final completed = value.playerState == yt.PlayerState.ended;
    final playing = switch (value.playerState) {
      yt.PlayerState.playing => true,
      yt.PlayerState.paused ||
      yt.PlayerState.ended ||
      yt.PlayerState.cued ||
      yt.PlayerState.unStarted => false,
      yt.PlayerState.buffering || yt.PlayerState.unknown => _snapshot.playing,
    };

    if (value.playerState == yt.PlayerState.playing) {
      // Native iframe timer is driving position; disable fallback ticker.
      _syncClock(false);
    }

    final next = _snapshot.copyWith(
      playing: playing,
      duration: resolvedDuration,
      speed: value.playbackRate,
      completed: completed,
    );
    _emit(next);
    _handler?.publishLogicalState(
      position: next.position,
      playing: next.playing,
      speed: next.speed,
      duration: next.duration,
    );
  }

  void _onYoutubeVideoState(yt.YoutubeVideoState state) {
    final nextPos = state.position;
    final total = _snapshot.duration;
    final clampedPos = total > Duration.zero && nextPos > total ? total : nextPos;
    final next = _snapshot.copyWith(position: clampedPos, completed: false);
    _emit(next);
    _handler?.publishLogicalState(
      position: clampedPos,
      playing: next.playing,
      speed: next.speed,
    );
  }

  Future<void> _ensurePlatformInitialized() async {
    if (!enablePlatformAudio || isFlutterTestEnv || kIsWeb || _platformAttempted) {
      return;
    }
    _platformAttempted = true;
    try {
      final handler = VoxAudioHandler(
        onRemotePlay: play,
        onRemotePause: pause,
        onSkipToNext: onRemoteSkipNext,
        onSkipToPrevious: onRemoteSkipPrevious,
        onLogicalSeek: seek,
        onRemoteSetSpeed: setSpeed,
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
    } on Object {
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
    _syncClock(autoPlay && _iframeController == null);

    if (_platformReady && _handler != null) {
      try {
        final artist = catalog.artistById(song.artistId);
        final album = catalog.albumById(song.albumId);
        await _handler!.syncTrack(
          song: song,
          artistName: artist.name,
          albumTitle: album.title,
          initialPosition: clampedPos,
          autoPlay: autoPlay,
        );
      } on Object {
        // Non-fatal: UI & YouTube playback keep working without notification card.
      }
    }

    final ytController = _iframeController;
    final videoId = song.youtubeVideoId;
    if (ytController != null && videoId.isNotEmpty) {
      try {
        final startSec = clampedPos.inMilliseconds / 1000.0;
        if (autoPlay) {
          await ytController.loadVideoById(
            videoId: videoId,
            startSeconds: startSec > 0 ? startSec : null,
          );
        } else {
          await ytController.cueVideoById(
            videoId: videoId,
            startSeconds: startSec > 0 ? startSec : null,
          );
        }
      } on Object catch (error) {
        return Err(
          UnexpectedVoxError('Could not load YouTube stream for ${song.title}: $error'),
        );
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> play() async {
    await _ensurePlatformInitialized();
    _emit(_snapshot.copyWith(playing: true, completed: false));
    _syncClock(_iframeController == null);
    _handler?.publishLogicalState(position: _snapshot.position, playing: true);

    final ytController = _iframeController;
    if (ytController != null) {
      try {
        await ytController.playVideo();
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
    _handler?.publishLogicalState(position: _snapshot.position, playing: false);

    final ytController = _iframeController;
    if (ytController != null) {
      try {
        await ytController.pauseVideo();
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
    _handler?.publishLogicalState(position: clamped, playing: _snapshot.playing);

    final ytController = _iframeController;
    if (ytController != null) {
      try {
        await ytController.seekTo(
          seconds: clampedMs / 1000.0,
          allowSeekAhead: true,
        );
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not seek playback: $error'));
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> setSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.0);
    _emit(_snapshot.copyWith(speed: clamped));
    _handler?.publishLogicalState(
      position: _snapshot.position,
      playing: _snapshot.playing,
      speed: clamped,
    );

    final ytController = _iframeController;
    if (ytController != null) {
      try {
        await ytController.setPlaybackRate(clamped);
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
    if (!running || isFlutterTestEnv) {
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
        _handler?.publishLogicalState(
          position: nextPos,
          playing: _snapshot.playing,
        );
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
    await _ytValueSub?.cancel();
    await _ytVideoStateSub?.cancel();
    await _iframeController?.close();
    await _handler?.disposeHandler();
    await _controller.close();
  }
}
