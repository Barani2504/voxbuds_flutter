import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';

/// Foreground `audio_service` MediaSession handler coordinating OS media
/// notifications, audio focus / becoming-noisy interruptions, and lock-screen
/// transport controls while the hidden YouTube IFrame WebView handles playback.
class VoxAudioHandler extends BaseAudioHandler with SeekHandler {
  /// Creates a [VoxAudioHandler].
  new({
    this.onRemotePlay,
    this.onRemotePause,
    this.onSkipToNext,
    this.onSkipToPrevious,
    this.onLogicalSeek,
    this.onRemoteSetSpeed,
  });

  /// Invoked when the OS notification / lock screen presses Play.
  final Future<void> Function()? onRemotePlay;

  /// Invoked when the OS notification / lock screen presses Pause.
  final Future<void> Function()? onRemotePause;

  /// Callback fired when user presses Skip Next on the lock screen or notification.
  final VoidCallback? onSkipToNext;

  /// Callback fired when user presses Skip Previous on the lock screen or notification.
  final VoidCallback? onSkipToPrevious;

  /// Callback fired when user seeks on the notification scrubber.
  final Future<void> Function(Duration logicalPosition)? onLogicalSeek;

  /// Callback fired when the OS media session requests a playback rate change.
  final Future<void> Function(double speed)? onRemoteSetSpeed;

  bool _playing = false;
  double _speed = 1;
  Duration _position = Duration.zero;
  StreamSubscription<void>? _noisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;

  /// Configures OS audio focus (`music`) and headphone unplug interruptions.
  Future<void> configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      unawaited(_noisySub?.cancel());
      _noisySub = session.becomingNoisyEventStream.listen((_) {
        unawaited(pause());
      });
      unawaited(_interruptionSub?.cancel());
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin && event.type == AudioInterruptionType.pause) {
          unawaited(pause());
        } else if (!event.begin &&
            event.type == AudioInterruptionType.pause &&
            !_playing) {
          // Leave paused until user resumes explicitly, keeping state synced.
          _broadcastState(playing: false);
        }
      });
    } on Object {
      // Safe no-op on targets without native AudioSession plugin support.
    }
  }

  /// Updates the OS MediaSession card (`MediaItem`) & playback state for [song].
  Future<void> syncTrack({
    required Song song,
    required String artistName,
    required String albumTitle,
    required Duration initialPosition,
    required bool autoPlay,
  }) async {
    _position = initialPosition;
    _playing = autoPlay;
    final thumbUrl = song.effectiveThumbnailUrl;
    mediaItem.add(
      MediaItem(
        id: song.youtubeVideoId.isNotEmpty ? song.youtubeVideoId : song.id,
        title: song.title,
        artist: artistName,
        album: albumTitle,
        duration: Duration(seconds: song.durationSeconds),
        artUri: thumbUrl.isNotEmpty ? Uri.tryParse(thumbUrl) : null,
      ),
    );
    _broadcastState(
      playing: autoPlay,
      position: initialPosition,
      speed: _speed,
    );
  }

  @override
  Future<void> play() async {
    _playing = true;
    _broadcastState(playing: true);
    final remote = onRemotePlay;
    if (remote != null) {
      await remote();
    }
  }

  @override
  Future<void> pause() async {
    _playing = false;
    _broadcastState(playing: false);
    final remote = onRemotePause;
    if (remote != null) {
      await remote();
    }
  }

  @override
  Future<void> seek(Duration position) async {
    _position = position;
    _broadcastState(playing: _playing, position: position);
    final remote = onLogicalSeek;
    if (remote != null) {
      await remote(position);
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 3.0);
    _speed = clamped;
    _broadcastState(playing: _playing, speed: clamped);
    final remote = onRemoteSetSpeed;
    if (remote != null) {
      await remote(clamped);
    }
  }

  @override
  Future<void> skipToNext() async {
    onSkipToNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    onSkipToPrevious?.call();
  }

  /// Syncs YouTube iframe state updates into the OS lock-screen notification.
  void publishLogicalState({
    required Duration position,
    required bool playing,
    double? speed,
    Duration? duration,
  }) {
    _position = position;
    _playing = playing;
    if (speed != null) {
      _speed = speed;
    }
    final currentItem = mediaItem.valueOrNull;
    if (duration != null &&
        duration > Duration.zero &&
        currentItem != null &&
        currentItem.duration != duration) {
      mediaItem.add(currentItem.copyWith(duration: duration));
    }
    _broadcastState(playing: playing, position: position, speed: _speed);
  }

  void _broadcastState({
    required bool playing,
    Duration? position,
    double? speed,
  }) {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: AudioProcessingState.ready,
        playing: playing,
        updatePosition: position ?? _position,
        speed: speed ?? _speed,
      ),
    );
  }

  /// Releases audio focus subscriptions when the app disposes.
  Future<void> disposeHandler() async {
    await _noisySub?.cancel();
    await _interruptionSub?.cancel();
    _noisySub = null;
    _interruptionSub = null;
  }
}
