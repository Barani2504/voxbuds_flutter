import 'dart:async';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/error/vox_error.dart';
import 'package:voxbuds/features/player/data/open_music_catalog_service.dart';
import 'package:voxbuds/features/player/data/vibetube_innertube_service.dart';
import 'package:voxbuds/features/player/data/vox_audio_handler.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/music_source.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart' as yt;

/// Production [MusicSource] combining `Code-Stride/VibeTube` InnerTube direct
/// audio stream extraction (`just_audio`) for reliable background & unblocked
/// playback on Android/iOS with `youtube_player_iframe` Web/fallback playback
/// and OS `audio_service` foreground media notifications.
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
      _initDirectAudioPlayer();
    }
  }

  /// Catalog repository providing artist & album metadata for MediaSession cards.
  final CatalogRepository catalog;

  /// Whether to initialize native `just_audio`, `youtube_player_iframe`, and `audio_service`.
  final bool enablePlatformAudio;

  /// Optional callback fired from lock-screen / MediaSession Skip Next.
  VoidCallback? onRemoteSkipNext;

  /// Optional callback fired from lock-screen / MediaSession Skip Previous.
  VoidCallback? onRemoteSkipPrevious;

  final StreamController<MusicPlaybackSnapshot> _controller =
      StreamController<MusicPlaybackSnapshot>.broadcast();

  ja.AudioPlayer? _audioPlayer;
  StreamSubscription<Duration>? _jaPosSub;
  StreamSubscription<Duration?>? _jaDurSub;
  StreamSubscription<ja.PlayerState>? _jaStateSub;
  StreamSubscription<ja.PlaybackEvent>? _jaEventSub;

  yt.YoutubePlayerController? _iframeController;
  StreamSubscription<yt.YoutubePlayerValue>? _ytValueSub;
  StreamSubscription<yt.YoutubeVideoState>? _ytVideoStateSub;

  VoxAudioHandler? _handler;
  bool _platformReady = false;
  bool _platformAttempted = false;
  bool _usingDirectAudio = false;
  bool _isLoadingDirect = false;
  bool _expectingAutoPlay = false;
  int _loadGeneration = 0;
  int _completedEmittedForGen = -1;
  Song? _activeSong;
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

  void _initDirectAudioPlayer() {
    try {
      final player = ja.AudioPlayer();
      _audioPlayer = player;
      _jaPosSub = player.positionStream.listen((pos) {
        if (!_usingDirectAudio || _isLoadingDirect) return;
        final total = _snapshot.duration;
        final clamped = total > Duration.zero && pos > total ? total : pos;
        final next = _snapshot.copyWith(position: clamped, completed: false);
        _emit(next);
        _handler?.publishLogicalState(
          position: clamped,
          playing: next.playing,
          speed: next.speed,
        );
      });
      _jaDurSub = player.durationStream.listen((dur) {
        if (!_usingDirectAudio || dur == null || dur <= Duration.zero) return;
        final next = _snapshot.copyWith(duration: dur);
        _emit(next);
        _handler?.publishLogicalState(
          position: next.position,
          playing: next.playing,
          speed: next.speed,
          duration: dur,
        );
      });
      _jaStateSub = player.playerStateStream.listen((state) {
        if (!_usingDirectAudio || _isLoadingDirect) return;
        final completed = state.processingState == ja.ProcessingState.completed;
        if (completed) {
          if (_completedEmittedForGen == _loadGeneration) return;
          _completedEmittedForGen = _loadGeneration;
        }
        final keepPlaying =
            _expectingAutoPlay &&
            (state.processingState == ja.ProcessingState.loading ||
                state.processingState == ja.ProcessingState.buffering);
        final isPlaying = !completed && (state.playing || keepPlaying);
        if (state.playing) {
          _expectingAutoPlay = false;
        }
        final next = _snapshot.copyWith(
          playing: isPlaying,
          completed: completed,
        );
        _emit(next);
        _handler?.publishLogicalState(
          position: next.position,
          playing: next.playing,
          speed: next.speed,
        );
      });
      _jaEventSub = player.playbackEventStream.listen(
        (_) {},
        onError: (Object _, StackTrace _) {
          if (!_usingDirectAudio || _isLoadingDirect) return;
          unawaited(_recoverFromDirectError(_loadGeneration));
        },
      );
    } on Object {
      _audioPlayer = null;
    }
  }

  Future<void> _recoverFromDirectError(int generation) async {
    if (generation != _loadGeneration) return;
    final song = _activeSong;
    if (song == null) return;
    _usingDirectAudio = false;
    final videoId = song.youtubeVideoId;
    if (videoId.isNotEmpty) {
      VibeTubeInnerTubeService.instance.invalidateStreamCache(videoId);
      final ytController = _iframeController;
      if (ytController != null) {
        try {
          _expectingAutoPlay = true;
          final startSec = _snapshot.position.inMilliseconds / 1000.0;
          await ytController.loadVideoById(
            videoId: videoId,
            startSeconds: startSec > 0 ? startSec : null,
          );
          return;
        } on Object {
          // Fall through to pause state cleanly.
        }
      }
    }
    if (generation == _loadGeneration) {
      _expectingAutoPlay = false;
      _emit(_snapshot.copyWith(playing: false));
    }
  }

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
      _ytVideoStateSub = controller.videoStateStream.listen(
        _onYoutubeVideoState,
      );
    } on Object {
      _iframeController = null;
    }
  }

  void _onYoutubeValue(yt.YoutubePlayerValue value) {
    if (_usingDirectAudio) return;
    final ytDuration = value.metaData.duration;
    final resolvedDuration = ytDuration > Duration.zero
        ? ytDuration
        : _snapshot.duration;
    final completed = value.playerState == yt.PlayerState.ended;
    if (completed) {
      if (_completedEmittedForGen == _loadGeneration) return;
      _completedEmittedForGen = _loadGeneration;
      _expectingAutoPlay = false;
    }
    final playing = switch (value.playerState) {
      yt.PlayerState.playing => () {
        _expectingAutoPlay = false;
        return true;
      }(),
      yt.PlayerState.paused => () {
        _expectingAutoPlay = false;
        return false;
      }(),
      yt.PlayerState.ended => false,
      yt.PlayerState.cued || yt.PlayerState.unStarted => _expectingAutoPlay,
      yt.PlayerState.buffering || yt.PlayerState.unknown => _snapshot.playing,
    };

    if (value.playerState == yt.PlayerState.playing) {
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
    if (_usingDirectAudio) return;
    final nextPos = state.position;
    final total = _snapshot.duration;
    final clampedPos = total > Duration.zero && nextPos > total
        ? total
        : nextPos;
    final next = _snapshot.copyWith(position: clampedPos, completed: false);
    _emit(next);
    _handler?.publishLogicalState(
      position: clampedPos,
      playing: next.playing,
      speed: next.speed,
    );
  }

  Future<void> _ensurePlatformInitialized() async {
    if (!enablePlatformAudio ||
        isFlutterTestEnv ||
        kIsWeb ||
        _platformAttempted) {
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
    final loadGen = ++_loadGeneration;
    _activeSong = song;
    _expectingAutoPlay = autoPlay;
    _completedEmittedForGen = -1;
    _isLoadingDirect = true;
    await _ensurePlatformInitialized();
    if (loadGen != _loadGeneration) return const Ok(null);

    final duration = Duration(seconds: song.durationSeconds);
    final clampedPos = duration > Duration.zero && initialPosition > duration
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

    if (_audioPlayer != null) {
      try {
        await _audioPlayer!.stop();
      } on Object {
        // Ignore stop errors on idle player.
      }
    }
    if (loadGen != _loadGeneration) return const Ok(null);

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
        // Non-fatal: UI & stream playback continue without OS notification card.
      }
    }

    final videoId = song.youtubeVideoId;
    final ytController = _iframeController;
    // Prefer the YouTube IFrame Player whenever a YouTube track is loaded and
    // an IFrame controller is mounted, keeping native direct streams as fallback
    // and playing Audius / Jamendo / iTunes streamUrls via `just_audio`.
    if (!isFlutterTestEnv && ytController != null && videoId.isNotEmpty) {
      _usingDirectAudio = false;
      _isLoadingDirect = false;
      unawaited(_audioPlayer?.pause());
      _syncClock(false);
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
        return const Ok(null);
      } on Object {
        // Fall through to VibeTube direct audio extraction below if IFrame fails.
      }
    }

    final directPlayer = _audioPlayer;
    if (!isFlutterTestEnv &&
        directPlayer != null &&
        song.streamUrl.isNotEmpty) {
      _isLoadingDirect = true;
      _usingDirectAudio = true;
      try {
        _syncClock(false);
        unawaited(_iframeController?.pauseVideo());
        await directPlayer
            .setUrl(song.streamUrl, initialPosition: clampedPos)
            .timeout(const Duration(seconds: 12));
        if (loadGen != _loadGeneration) return const Ok(null);
        if (autoPlay) {
          unawaited(directPlayer.play());
        } else {
          await directPlayer.pause();
        }
        return const Ok(null);
      } on Object catch (error) {
        if (loadGen == _loadGeneration && song.youtubeVideoId.isEmpty) {
          // Try iTunes preview fallback before failing a broken Audius/Jamendo stream.
          try {
            final artistName = catalog.artistById(song.artistId).name;
            final matches = await OpenMusicCatalogService.instance
                .searchItunesTracks('${song.title} $artistName', limit: 2);
            if (loadGen != _loadGeneration) return const Ok(null);
            if (matches.isNotEmpty && matches.first.streamUrl.isNotEmpty) {
              await directPlayer
                  .setUrl(
                    matches.first.streamUrl,
                    initialPosition: Duration.zero,
                  )
                  .timeout(const Duration(seconds: 10));
              if (loadGen != _loadGeneration) return const Ok(null);
              if (autoPlay) {
                unawaited(directPlayer.play());
              }
              return const Ok(null);
            }
          } on Object {
            // Fall through to error return below.
          }
          _usingDirectAudio = false;
          _expectingAutoPlay = false;
          _emit(_snapshot.copyWith(playing: false));
          return Err(
            UnexpectedVoxError(
              'Could not play stream for "${song.title}": $error',
            ),
          );
        }
      } finally {
        if (loadGen == _loadGeneration) {
          _isLoadingDirect = false;
        }
      }
    }

    if (!isFlutterTestEnv &&
        !kIsWeb &&
        directPlayer != null &&
        videoId.isNotEmpty) {
      _isLoadingDirect = true;
      _usingDirectAudio = true;
      try {
        final stream = await _setDirectUrlWithRetry(
          directPlayer,
          videoId,
          clampedPos,
          loadGen,
        );
        if (loadGen != _loadGeneration) return const Ok(null);
        if (stream != null) {
          _syncClock(false);
          unawaited(_iframeController?.pauseVideo());
          if (stream.duration > Duration.zero) {
            _emit(_snapshot.copyWith(duration: stream.duration));
          }
          if (autoPlay) {
            unawaited(directPlayer.play());
          } else {
            await directPlayer.pause();
          }
          return const Ok(null);
        }
      } on Object {
        // Fall through to error return below.
      } finally {
        if (loadGen == _loadGeneration) {
          _isLoadingDirect = false;
        }
      }
    }

    _usingDirectAudio = false;
    _isLoadingDirect = false;
    unawaited(_audioPlayer?.pause());

    if (!isFlutterTestEnv && !kIsWeb && videoId.isNotEmpty) {
      _syncClock(false);
      _emit(_snapshot.copyWith(playing: false));
      return Err(
        UnexpectedVoxError(
          'Could not resolve playable stream for "${song.title}". Check internet connection.',
        ),
      );
    }

    _syncClock(autoPlay && _iframeController == null);
    return const Ok(null);
  }

  Future<VibeTubeAudioStream?> _setDirectUrlWithRetry(
    ja.AudioPlayer player,
    String videoId,
    Duration initialPosition,
    int loadGen,
  ) async {
    Future<bool> tryAttach(VibeTubeAudioStream stream) async {
      // First try direct ExoPlayer/AVPlayer HTTP without custom UA header to avoid
      // loopback proxy overhead on Android; fall back to matched User-Agent.
      try {
        await player
            .setUrl(stream.url, initialPosition: initialPosition)
            .timeout(const Duration(seconds: 12));
        return true;
      } on Object {
        if (loadGen != _loadGeneration) return false;
        if (stream.userAgent.isEmpty) rethrow;
        await player
            .setUrl(
              stream.url,
              headers: {'User-Agent': stream.userAgent},
              initialPosition: initialPosition,
            )
            .timeout(const Duration(seconds: 12));
        return true;
      }
    }

    final stream = await VibeTubeInnerTubeService.instance.resolveAudioStream(
      videoId,
    );
    if (loadGen != _loadGeneration || stream == null) return null;
    try {
      if (await tryAttach(stream)) return stream;
    } on Object {
      if (loadGen != _loadGeneration) return null;
      VibeTubeInnerTubeService.instance.invalidateStreamCache(videoId);
      final fresh = await VibeTubeInnerTubeService.instance.resolveAudioStream(
        videoId,
      );
      if (loadGen != _loadGeneration || fresh == null) return null;
      if (await tryAttach(fresh)) return fresh;
    }
    return null;
  }

  @override
  Future<Result<void>> play() async {
    await _ensurePlatformInitialized();
    _expectingAutoPlay = true;
    _emit(_snapshot.copyWith(playing: true, completed: false));
    _handler?.publishLogicalState(position: _snapshot.position, playing: true);

    if (_usingDirectAudio && _audioPlayer != null) {
      try {
        if (_audioPlayer!.processingState == ja.ProcessingState.completed) {
          await _audioPlayer!.seek(Duration.zero);
        }
        unawaited(_audioPlayer!.play());
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not resume playback: $error'));
      }
      return const Ok(null);
    }

    _syncClock(_iframeController == null);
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
    _expectingAutoPlay = false;
    _emit(_snapshot.copyWith(playing: false));
    _syncClock(false);
    _handler?.publishLogicalState(position: _snapshot.position, playing: false);

    if (_usingDirectAudio && _audioPlayer != null) {
      try {
        await _audioPlayer!.pause();
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not pause playback: $error'));
      }
      return const Ok(null);
    }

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
    final clampedMs = maxMs > 0
        ? position.inMilliseconds.clamp(0, maxMs)
        : math.max(0, position.inMilliseconds);
    final clamped = Duration(milliseconds: clampedMs);
    _emit(_snapshot.copyWith(position: clamped, completed: false));
    _handler?.publishLogicalState(
      position: clamped,
      playing: _snapshot.playing,
    );

    if (_usingDirectAudio && _audioPlayer != null) {
      try {
        await _audioPlayer!.seek(clamped);
      } on Object catch (error) {
        return Err(UnexpectedVoxError('Could not seek playback: $error'));
      }
      return const Ok(null);
    }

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

    if (_usingDirectAudio && _audioPlayer != null) {
      try {
        await _audioPlayer!.setSpeed(clamped);
      } on Object catch (error) {
        return Err(
          UnexpectedVoxError('Could not update playback speed: $error'),
        );
      }
      return const Ok(null);
    }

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
    await _jaPosSub?.cancel();
    await _jaDurSub?.cancel();
    await _jaStateSub?.cancel();
    await _jaEventSub?.cancel();
    await _audioPlayer?.dispose();
    await _ytValueSub?.cancel();
    await _ytVideoStateSub?.cancel();
    await _iframeController?.close();
    await _handler?.disposeHandler();
    await _controller.close();
  }
}
