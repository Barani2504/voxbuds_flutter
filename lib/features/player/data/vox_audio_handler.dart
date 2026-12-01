import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';

/// Foreground `audio_service` MediaSession handler coordinating Android media
/// notifications, audio focus/becoming-noisy handling, and `just_audio` loops.
class VoxAudioHandler extends BaseAudioHandler with SeekHandler {
  /// Creates a [VoxAudioHandler].
  VoxAudioHandler({
    VoidCallback? onSkipToNext,
    VoidCallback? onSkipToPrevious,
    void Function(Duration logicalPosition)? onLogicalSeek,
  }) : _onSkipToNext = onSkipToNext,
       _onSkipToPrevious = onSkipToPrevious,
       _onLogicalSeek = onLogicalSeek;

  AudioPlayer? _player;
  final VoidCallback? _onSkipToNext;
  final VoidCallback? _onSkipToPrevious;
  final void Function(Duration logicalPosition)? _onLogicalSeek;

  /// Configures audio session focus and headphone unplug interruption handling.
  Future<void> configureAudioSession() async {
    final player = _player ??= AudioPlayer();
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());
    session.becomingNoisyEventStream.listen((_) {
      pause();
    });
    player.playerStateStream.listen((state) {
      _broadcastState(playing: state.playing, speed: player.speed);
    });
  }

  /// Loads a legal CC0 asset stem and updates the system MediaSession card.
  Future<void> loadSong({
    required Song song,
    required String artistName,
    required String albumTitle,
    Duration initialPosition = Duration.zero,
    bool autoPlay = true,
  }) async {
    final player = _player ??= AudioPlayer();
    mediaItem.add(
      MediaItem(
        id: song.id,
        title: song.title,
        artist: artistName,
        album: albumTitle,
        duration: Duration(seconds: song.durationSeconds),
      ),
    );
    await player.setAsset(song.audioAssetPath);
    await player.setLoopMode(LoopMode.one);
    if (initialPosition > Duration.zero) {
      // Map logical position modulo loop stem length so stem audio stays seamless.
      final stemDur = player.duration;
      if (stemDur != null && stemDur > Duration.zero) {
        await player.seek(
          Duration(
            milliseconds: initialPosition.inMilliseconds % stemDur.inMilliseconds,
          ),
        );
      }
    }
    _broadcastState(
      playing: autoPlay,
      position: initialPosition,
      speed: player.speed,
    );
    if (autoPlay) {
      unawaited(player.play());
    } else {
      await player.pause();
    }
  }

  @override
  Future<void> play() async {
    await _player?.play();
    _broadcastState(playing: true);
  }

  @override
  Future<void> pause() async {
    await _player?.pause();
    _broadcastState(playing: false);
  }

  @override
  Future<void> seek(Duration position) async {
    _onLogicalSeek?.call(position);
    final player = _player;
    final stemDur = player?.duration;
    if (player != null && stemDur != null && stemDur > Duration.zero) {
      await player.seek(
        Duration(milliseconds: position.inMilliseconds % stemDur.inMilliseconds),
      );
    }
    _broadcastState(
      playing: player?.playing ?? false,
      position: position,
      speed: player?.speed ?? 1.0,
    );
  }

  @override
  Future<void> setSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 3.0);
    await _player?.setSpeed(clamped);
    _broadcastState(
      playing: _player?.playing ?? false,
      speed: clamped,
    );
  }

  @override
  Future<void> skipToNext() async {
    _onSkipToNext?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    _onSkipToPrevious?.call();
  }

  /// Syncs external logical clock updates into the Android lock-screen notification.
  void publishLogicalPosition(Duration position, {required bool playing}) {
    _broadcastState(
      playing: playing,
      position: position,
      speed: _player?.speed ?? 1.0,
    );
  }

  void _broadcastState({
    required bool playing,
    Duration? position,
    double speed = 1.0,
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
        updatePosition: position ?? playbackState.value.updatePosition,
        speed: speed,
      ),
    );
  }

  /// Releases the underlying `AudioPlayer`.
  Future<void> disposePlayer() async {
    await _player?.dispose();
    _player = null;
  }
}
