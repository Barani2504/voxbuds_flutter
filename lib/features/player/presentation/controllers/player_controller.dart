import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/backend/supabase_backend_service.dart';
import 'package:voxbuds/core/error/vox_error.dart';
import 'package:voxbuds/core/theme/crew_identity.dart';
import 'package:voxbuds/features/home/data/vox_home_widget_bridge.dart';
import 'package:voxbuds/features/player/data/dominant_color_extractor.dart';
import 'package:voxbuds/features/player/data/just_audio_music_source.dart';
import 'package:voxbuds/features/player/data/mock_catalog_repository.dart';
import 'package:voxbuds/features/player/data/open_music_catalog_service.dart';
import 'package:voxbuds/features/player/domain/catalog_models.dart';
import 'package:voxbuds/features/player/domain/catalog_repository.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';
import 'package:voxbuds/features/player/domain/music_source.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart' as yt;

/// Cover presentation style in `NowPlaying`.
enum PlayerArtStyle {
  /// Flat square cover art (`radius 6`).
  cover,

  /// Spinning vinyl record with tonearm.
  vinyl,
}

/// Catalog data source provider (YouTube-backed global + Indian music catalog).
final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => const YoutubeCatalogRepository(),
);

/// Live VibeTube + Audius + Jamendo music feed.
final liveCatalogProvider = FutureProvider<List<Song>>(
  (ref) => ref.watch(catalogRepositoryProvider).fetchGlobalMusicCatalog(),
);

/// Resolves high-resolution music-related artwork for the currently playing track.
final FutureProvider<String> currentTrackArtworkProvider =
    FutureProvider<String>((ref) async {
      final song = ref.watch(
        playerControllerProvider.select((s) => s.currentSong),
      );
      final artist = ref.read(catalogRepositoryProvider).artistById(song.artistId);
      final fallbackUrl = song.effectiveThumbnailUrl;
      if (isFlutterTestEnv || song.title.isEmpty) return fallbackUrl;

      final isAlreadyAlbumArt =
          fallbackUrl.isNotEmpty && !fallbackUrl.contains('i.ytimg.com');
      if (isAlreadyAlbumArt) return fallbackUrl;

      final enriched = await OpenMusicCatalogService.instance
          .resolveRelatedArtwork(title: song.title, artist: artist.name);
      if (enriched != null && enriched.isNotEmpty) {
        return enriched;
      }
      return fallbackUrl;
    });

/// Cached `compute()` isolate dominant backdrop color extractor.
final dominantColorCacheProvider = Provider<DominantColorCache>(
  (ref) => DominantColorCache(),
);

/// Audio playback engine provider (`youtube_player_iframe` + `audio_service`).
final musicSourceProvider = Provider<MusicSource>((ref) {
  final catalog = ref.watch(catalogRepositoryProvider);
  final source = YoutubeMusicSource(catalog: catalog);
  ref.onDispose(source.dispose);
  return source;
});

/// Exposes the root `YoutubePlayerController` when mounted outside headless tests.
final youtubePlayerControllerProvider = Provider<yt.YoutubePlayerController?>((
  ref,
) {
  final source = ref.watch(musicSourceProvider);
  return source is YoutubeMusicSource ? source.iframeController : null;
});

/// Reactive playback, queue, and Echo state backing Player, Search, Library, and Orb.
@immutable
class PlayerState {
  /// Creates a [PlayerState].
  const new({
    required this.currentSong,
    required this.playing,
    required this.position,
    required this.userQueue,
    required this.contextQueue,
    required this.contextName,
    required this.autoplay,
    required this.likedIds,
    required this.hiddenIds,
    required this.shuffle,
    required this.repeat,
    required this.quality,
    required this.speed,
    required this.activeDevice,
    required this.scrubbing,
    required this.artStyle,
    required this.activeCircleId,
    required this.echoesBySong,
    required this.echoBurstCount,
    this.sleepTimerLabel,
    this.activeEchoPreview,
    this.notice,
  });

  /// Active track.
  final Song currentSong;

  /// Whether audio is currently playing.
  final bool playing;

  /// Current playback offset within [currentSong].
  final Duration position;

  /// User-queued tracks (always play before [contextQueue]).
  final List<Song> userQueue;

  /// Context queue (playlist, album, or search results).
  final List<Song> contextQueue;

  /// Display title of the active playback context.
  final String contextName;

  /// Autoplay similar tracks after queue exhaustion.
  final bool autoplay;

  /// Set of hearted [Song.id] entries.
  final Set<String> likedIds;

  /// Set of hidden [Song.id] entries.
  final Set<String> hiddenIds;

  /// Active shuffle mode.
  final ShuffleMode shuffle;

  /// Active repeat mode.
  final VoxRepeatMode repeat;

  /// Stream quality setting.
  final AudioQualityTier quality;

  /// Playback speed (`0.5..3.0`).
  final double speed;

  /// Selected output device name.
  final String activeDevice;

  /// True while dragging `ScrubWave`.
  final bool scrubbing;

  /// Cover or vinyl representation in `NowPlaying`.
  final PlayerArtStyle artStyle;

  /// Active chat/circle filter for Echo visibility.
  final String activeCircleId;

  /// Echo markers indexed by `Song.id`.
  final Map<String, List<EchoMarker>> echoesBySong;

  /// Monotonically incremented when crossing an Echo timestamp to fire `RingBurst`.
  final int echoBurstCount;

  /// Optional active sleep timer label.
  final String? sleepTimerLabel;

  /// Currently displayed Echo preview triggered when playback crossed a marker.
  final EchoMarker? activeEchoPreview;

  /// Ephemeral user-facing action feedback toast.
  final String? notice;

  /// Normalized progress in `0.0..1.0`.
  double get progress {
    if (currentSong.durationSeconds <= 0) return 0;
    return (position.inMilliseconds / (currentSong.durationSeconds * 1000))
        .clamp(0.0, 1.0);
  }

  /// Echo markers visible on [currentSong] for [activeCircleId].
  List<EchoMarker> get visibleEchoes {
    final all = echoesBySong[currentSong.id] ?? const <EchoMarker>[];
    return all.where((e) => e.circleId == activeCircleId).toList();
  }

  /// Whether [songId] is hearted.
  bool isLiked(String songId) => likedIds.contains(songId);

  /// Recommended autoplay tracks excluding the current artist & active context.
  List<Song> autoplaySuggestions(List<Song> catalogSongs) {
    final contextIds = contextQueue.map((s) => s.id).toSet();
    return catalogSongs
        .where(
          (s) =>
              s.id != currentSong.id &&
              s.artistId != currentSong.artistId &&
              !contextIds.contains(s.id) &&
              !hiddenIds.contains(s.id),
        )
        .take(5)
        .toList();
  }

  /// Returns a copy with updated fields.
  PlayerState copyWith({
    Song? currentSong,
    bool? playing,
    Duration? position,
    List<Song>? userQueue,
    List<Song>? contextQueue,
    String? contextName,
    bool? autoplay,
    Set<String>? likedIds,
    Set<String>? hiddenIds,
    ShuffleMode? shuffle,
    VoxRepeatMode? repeat,
    AudioQualityTier? quality,
    double? speed,
    String? activeDevice,
    bool? scrubbing,
    PlayerArtStyle? artStyle,
    String? activeCircleId,
    Map<String, List<EchoMarker>>? echoesBySong,
    int? echoBurstCount,
    String? sleepTimerLabel,
    bool clearSleepTimer = false,
    EchoMarker? activeEchoPreview,
    bool clearEchoPreview = false,
    String? notice,
    bool clearNotice = false,
  }) {
    return PlayerState(
      currentSong: currentSong ?? this.currentSong,
      playing: playing ?? this.playing,
      position: position ?? this.position,
      userQueue: userQueue ?? this.userQueue,
      contextQueue: contextQueue ?? this.contextQueue,
      contextName: contextName ?? this.contextName,
      autoplay: autoplay ?? this.autoplay,
      likedIds: likedIds ?? this.likedIds,
      hiddenIds: hiddenIds ?? this.hiddenIds,
      shuffle: shuffle ?? this.shuffle,
      repeat: repeat ?? this.repeat,
      quality: quality ?? this.quality,
      speed: speed ?? this.speed,
      activeDevice: activeDevice ?? this.activeDevice,
      scrubbing: scrubbing ?? this.scrubbing,
      artStyle: artStyle ?? this.artStyle,
      activeCircleId: activeCircleId ?? this.activeCircleId,
      echoesBySong: echoesBySong ?? this.echoesBySong,
      echoBurstCount: echoBurstCount ?? this.echoBurstCount,
      sleepTimerLabel: clearSleepTimer
          ? null
          : (sleepTimerLabel ?? this.sleepTimerLabel),
      activeEchoPreview: clearEchoPreview
          ? null
          : (activeEchoPreview ?? this.activeEchoPreview),
      notice: clearNotice ? null : (notice ?? this.notice),
    );
  }
}

/// Coordinates `MusicSource`, queue priority, Echo previews, and `BeatClockScope`.
final playerControllerProvider =
    NotifierProvider<PlayerController, PlayerState>(PlayerController.new);

/// Player business logic notifier.
class PlayerController extends Notifier<PlayerState> {
  StreamSubscription<MusicPlaybackSnapshot>? _sub;
  final Map<String, DateTime> _lastEchoTriggeredAt = <String, DateTime>{};
  int _lastPositionSec = 75;
  String? _lastSyncedWidgetSongId;
  bool? _lastSyncedWidgetPlaying;

  @override
  PlayerState build() {
    final catalog = ref.read(catalogRepositoryProvider);
    final source = ref.read(musicSourceProvider);
    if (source is YoutubeMusicSource) {
      source
        ..onRemoteSkipNext = () {
          unawaited(next());
        }
        ..onRemoteSkipPrevious = () {
          unawaited(prev());
        };
    }

    final initialPlaylist = catalog.playlistById('p1');
    final initialSong = catalog.songById('s1');
    final initialContext = initialPlaylist.songIds
        .where((id) => id != initialSong.id)
        .map(catalog.songById)
        .toList();

    final seededEchoes = <String, List<EchoMarker>>{};
    for (final song in catalog.songs) {
      final list = catalog.echoesForSong(song.id);
      if (list.isNotEmpty) {
        seededEchoes[song.id] = list;
      }
    }

    unawaited(_sub?.cancel());
    _sub = source.stateStream.listen(_onSnapshot);
    ref.onDispose(() {
      unawaited(_sub?.cancel());
      _sub = null;
    });

    // Seed source position without auto-starting noisy timers in widget tests.
    unawaited(
      source.loadTrack(
        initialSong,
        initialPosition: const Duration(seconds: 75),
        autoPlay: false,
      ),
    );
    if (!isFlutterTestEnv) {
      unawaited(_hydrateFromBackend());
    }

    return PlayerState(
      currentSong: initialSong,
      playing: false,
      position: const Duration(seconds: 75),
      userQueue: [catalog.songById('s10'), catalog.songById('s13')],
      contextQueue: initialContext,
      contextName: initialPlaylist.title,
      autoplay: true,
      likedIds: const {'s1', 's4', 's10', 's16', 's25', 's29', 's18'},
      hiddenIds: const {},
      shuffle: ShuffleMode.off,
      repeat: VoxRepeatMode.off,
      quality: AudioQualityTier.lossless,
      speed: 1,
      activeDevice: 'This phone',
      scrubbing: false,
      artStyle: PlayerArtStyle.cover,
      activeCircleId: 'c1',
      echoesBySong: seededEchoes,
      echoBurstCount: 0,
    );
  }

  Future<void> _hydrateFromBackend() async {
    final backend = ref.read(supabaseBackendProvider);
    if (!backend.isReady) return;
    final catalog = ref.read(catalogRepositoryProvider);

    final bundle = await backend.fetchDynamicTracks();
    if (!ref.mounted) return;
    if (bundle != null && bundle.songs.isNotEmpty) {
      catalog.registerDynamicTracks(
        songs: bundle.songs,
        artists: bundle.artists,
        albums: bundle.albums,
      );
    }

    final userState = await backend.fetchUserState();
    if (!ref.mounted) return;
    if (userState != null) {
      state = state.copyWith(
        likedIds: userState.likedIds.isNotEmpty
            ? userState.likedIds
            : state.likedIds,
        hiddenIds: userState.hiddenIds,
        activeDevice: userState.activeDevice,
      );
    }

    final remoteEchoes = await backend.fetchTrackEchoes();
    if (!ref.mounted) return;
    if (remoteEchoes != null && remoteEchoes.isNotEmpty) {
      final merged = Map<String, List<EchoMarker>>.from(state.echoesBySong);
      for (final echo in remoteEchoes) {
        final list = List<EchoMarker>.from(merged[echo.songId] ?? const []);
        if (!list.any((e) => e.id == echo.id)) {
          list.add(echo);
          merged[echo.songId] = list;
        }
      }
      state = state.copyWith(echoesBySong: merged);
    }
  }

  void _onSnapshot(MusicPlaybackSnapshot snapshot) {
    if (snapshot.completed) {
      unawaited(next());
      return;
    }

    final sec = snapshot.position.inSeconds;
    EchoMarker? triggered;
    var burstCount = state.echoBurstCount;
    if (snapshot.playing && sec != _lastPositionSec) {
      final now = DateTime.now();
      for (final echo in state.visibleEchoes) {
        final crossed =
            _lastPositionSec < echo.atSeconds &&
            sec >= echo.atSeconds &&
            sec - echo.atSeconds <= 3;
        if (!crossed) continue;
        final lastAt = _lastEchoTriggeredAt[echo.id];
        if (lastAt == null || now.difference(lastAt).inSeconds >= 8) {
          _lastEchoTriggeredAt[echo.id] = now;
          triggered = echo;
          burstCount++;
          break;
        }
      }
    }
    _lastPositionSec = sec;

    state = state.copyWith(
      playing: snapshot.playing,
      position: snapshot.position,
      speed: snapshot.speed,
      activeEchoPreview: triggered ?? state.activeEchoPreview,
      echoBurstCount: burstCount,
    );
    _syncBeatSource();
    _syncHomeWidgetIfNeeded();
  }

  void _syncBeatSource() {
    final seed = int.tryParse(state.currentSong.id.replaceFirst('s', '')) ?? 1;
    ref
        .read(beatSourceProvider.notifier)
        .setTrack(
          bpm: state.currentSong.bpm,
          playing: state.playing,
          seed: seed,
        );
  }

  void _syncHomeWidgetIfNeeded() {
    if (_lastSyncedWidgetSongId == state.currentSong.id &&
        _lastSyncedWidgetPlaying == state.playing) {
      return;
    }
    _lastSyncedWidgetSongId = state.currentSong.id;
    _lastSyncedWidgetPlaying = state.playing;
    final artist = ref
        .read(catalogRepositoryProvider)
        .artistById(state.currentSong.artistId);
    unawaited(
      ref
          .read(voxHomeWidgetBridgeProvider)
          .syncState(
            trackTitle: state.currentSong.title,
            artistName: artist.name,
            playing: state.playing,
            livePulseLabel: '2 rooms live • Your crew',
          ),
    );
  }

  /// Toggles play/pause.
  Future<void> togglePlay() async {
    final source = ref.read(musicSourceProvider);
    final nextPlaying = !state.playing;
    state = state.copyWith(playing: nextPlaying);
    _syncBeatSource();
    _syncHomeWidgetIfNeeded();
    if (nextPlaying) {
      await source.play();
    } else {
      await source.pause();
    }
  }

  /// Starts playing [song], replacing context queue when [contextIds] is provided.
  Future<void> playSong(
    Song song, {
    List<String>? contextIds,
    String? contextName,
  }) async {
    final catalog = ref.read(catalogRepositoryProvider);
    var updatedContext = state.contextQueue;
    if (contextIds != null) {
      var rest = contextIds
          .where((id) => id != song.id)
          .map(catalog.songById)
          .toList();
      if (state.shuffle == ShuffleMode.smart) {
        rest = smartShuffleSongs(rest);
      } else if (state.shuffle == ShuffleMode.on) {
        rest = [...rest]..shuffle();
      }
      updatedContext = rest;
    }

    _lastPositionSec = 0;
    state = state.copyWith(
      currentSong: song,
      playing: true,
      position: Duration.zero,
      contextQueue: updatedContext,
      contextName: contextName ?? state.contextName,
      clearEchoPreview: true,
    );
    _syncBeatSource();
    _syncHomeWidgetIfNeeded();
    final result = await ref.read(musicSourceProvider).loadTrack(song);
    if (result case Err(:final error)) {
      if (state.currentSong.id == song.id) {
        state = state.copyWith(
          playing: false,
          notice: error.message,
        );
        _syncBeatSource();
        _syncHomeWidgetIfNeeded();
      }
    }
  }

  /// Seeks to normalized progress (`0.0..1.0`).
  Future<void> seekProgress(double normalized) async {
    final clamped = normalized.clamp(0.0, 0.999);
    final targetMs = (clamped * state.currentSong.durationSeconds * 1000)
        .round();
    final target = Duration(milliseconds: targetMs);
    _lastPositionSec = target.inSeconds;
    state = state.copyWith(position: target);
    await ref.read(musicSourceProvider).seek(target);
  }

  /// Marks active waveform scrubbing for `BeatClock` half-tempo modulation.
  void setScrubbing(bool scrubbing) {
    if (state.scrubbing == scrubbing) return;
    state = state.copyWith(scrubbing: scrubbing);
    ref.read(beatSourceProvider.notifier).setScrubbing(scrubbing);
  }

  /// Advances to next track (`userQueue` -> `contextQueue` -> `autoplay`).
  Future<void> next() async {
    final catalog = ref.read(catalogRepositoryProvider);
    if (state.repeat == VoxRepeatMode.one) {
      await seekProgress(0);
      return;
    }
    if (state.userQueue.isNotEmpty) {
      final upcoming = state.userQueue.first;
      final rest = state.userQueue.sublist(1);
      state = state.copyWith(userQueue: rest);
      await playSong(upcoming);
      return;
    }
    if (state.contextQueue.isNotEmpty) {
      final previous = state.currentSong;
      final upcoming = state.contextQueue.first;
      final rest = state.contextQueue.sublist(1);
      final nextQueue = state.repeat == VoxRepeatMode.all
          ? [...rest, previous]
          : rest;
      state = state.copyWith(contextQueue: nextQueue);
      await playSong(upcoming);
      return;
    }
    if (state.autoplay) {
      if (!isFlutterTestEnv && state.currentSong.youtubeVideoId.isNotEmpty) {
        final related = await catalog.fetchRelatedSongs(
          state.currentSong.youtubeVideoId,
        );
        final fresh = related
            .where((s) => s.id != state.currentSong.id && !state.hiddenIds.contains(s.id))
            .toList();
        if (fresh.isNotEmpty) {
          await playSong(
            fresh.first,
            contextIds: fresh.map((s) => s.id).toList(),
            contextName: 'VibeTube Radio',
          );
          return;
        }
      }
      final suggestions = state.autoplaySuggestions(catalog.songs);
      final upcoming = suggestions.isNotEmpty
          ? suggestions.first
          : catalog.songs.first;
      await playSong(upcoming);
      return;
    }
    state = state.copyWith(playing: false, position: Duration.zero);
    _syncBeatSource();
    await ref.read(musicSourceProvider).pause();
  }

  /// Restarts current track if past 8% or moves to previous track.
  Future<void> prev() async {
    if (state.progress > 0.08) {
      await seekProgress(0);
      return;
    }
    final catalog = ref.read(catalogRepositoryProvider);
    final songs = catalog.songs;
    final idx = songs.indexWhere((s) => s.id == state.currentSong.id);
    final prevSong = idx <= 0 ? songs.last : songs[idx - 1];
    state = state.copyWith(
      contextQueue: [state.currentSong, ...state.contextQueue],
    );
    await playSong(prevSong);
  }

  /// Appends [song] to user queue.
  void addToQueue(Song song) {
    state = state.copyWith(
      userQueue: [...state.userQueue, song],
      notice: 'Added "${song.title}" to queue',
    );
  }

  /// Inserts [song] at the head of user queue.
  void playNext(Song song) {
    state = state.copyWith(
      userQueue: [song, ...state.userQueue],
      notice: '"${song.title}" plays next',
    );
  }

  /// Removes [songId] from user queue.
  void removeFromQueue(String songId) {
    final idx = state.userQueue.indexWhere((s) => s.id == songId);
    if (idx < 0) return;
    final nextQueue = [...state.userQueue]..removeAt(idx);
    state = state.copyWith(userQueue: nextQueue);
  }

  /// Reorders user queue (`newIndex` pre-adjusted by `SliverReorderableList.onReorderItem`).
  void reorderUserQueue(int oldIndex, int newIndex) {
    final updated = [...state.userQueue];
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex.clamp(0, updated.length), moved);
    state = state.copyWith(userQueue: updated);
  }

  /// Clears user queue.
  void clearQueue() {
    state = state.copyWith(userQueue: const [], notice: 'Queue cleared');
  }

  /// Toggles autoplay of similar songs.
  void setAutoplay(bool enabled) {
    state = state.copyWith(autoplay: enabled);
  }

  /// Toggles heart state on [songId].
  void toggleLike(String songId) {
    final nextLikes = {...state.likedIds};
    final added = !nextLikes.remove(songId);
    if (added) nextLikes.add(songId);
    state = state.copyWith(
      likedIds: nextLikes,
      notice: added ? 'Added to Liked Songs' : 'Removed from Liked Songs',
    );
    unawaited(
      ref.read(supabaseBackendProvider).syncUserState(likedIds: nextLikes),
    );
  }

  /// Hides [songId] from future autoplay suggestions.
  void hideSong(String songId) {
    final nextHidden = {...state.hiddenIds, songId};
    state = state.copyWith(
      hiddenIds: nextHidden,
      notice: 'Hidden. Recommendations will play less like this.',
    );
    unawaited(
      ref.read(supabaseBackendProvider).syncUserState(hiddenIds: nextHidden),
    );
  }

  /// Cycles shuffle mode (`off` -> `on` -> `smart`).
  void cycleShuffle() {
    final nextMode = switch (state.shuffle) {
      ShuffleMode.off => ShuffleMode.on,
      ShuffleMode.on => ShuffleMode.smart,
      ShuffleMode.smart => ShuffleMode.off,
    };
    final reordered = switch (nextMode) {
      ShuffleMode.off => state.contextQueue,
      ShuffleMode.on => [...state.contextQueue]..shuffle(),
      ShuffleMode.smart => smartShuffleSongs(state.contextQueue),
    };
    final msg = switch (nextMode) {
      ShuffleMode.off => 'Shuffle off',
      ShuffleMode.on => 'Shuffle on',
      ShuffleMode.smart => 'Smart Shuffle, no artist back to back',
    };
    state = state.copyWith(
      shuffle: nextMode,
      contextQueue: reordered,
      notice: msg,
    );
  }

  /// Cycles repeat mode (`off` -> `all` -> `one`).
  void cycleRepeat() {
    final nextMode = switch (state.repeat) {
      VoxRepeatMode.off => VoxRepeatMode.all,
      VoxRepeatMode.all => VoxRepeatMode.one,
      VoxRepeatMode.one => VoxRepeatMode.off,
    };
    state = state.copyWith(repeat: nextMode);
  }

  /// Sets playback speed (`0.5..3.0`).
  Future<void> setSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 3.0);
    state = state.copyWith(speed: clamped);
    await ref.read(musicSourceProvider).setSpeed(clamped);
  }

  /// Updates audio streaming quality tier.
  void setQuality(AudioQualityTier quality) {
    state = state.copyWith(
      quality: quality,
      notice: 'Audio quality set to ${quality.label}',
    );
  }

  /// Sets or clears sleep timer label.
  void setSleepTimer(String? label) {
    state = label == null
        ? state.copyWith(clearSleepTimer: true, notice: 'Sleep timer off')
        : state.copyWith(sleepTimerLabel: label, notice: 'Sleep timer, $label');
  }

  /// Selects playback output device label.
  void setDevice(String device) {
    state = state.copyWith(activeDevice: device);
    unawaited(
      ref.read(supabaseBackendProvider).syncUserState(activeDevice: device),
    );
  }

  /// Toggles cover vs vinyl art presentation.
  void toggleArtStyle() {
    state = state.copyWith(
      artStyle: state.artStyle == PlayerArtStyle.cover
          ? PlayerArtStyle.vinyl
          : PlayerArtStyle.cover,
    );
  }

  /// Pins a new Echo marker on [songId] at the active circle scope.
  void addEcho({
    required String songId,
    required int atSeconds,
    required EchoKind kind,
    String? text,
    String? emoji,
    int? voiceDurationSeconds,
  }) {
    final marker = EchoMarker(
      id: 'echo_${DateTime.now().microsecondsSinceEpoch}',
      songId: songId,
      atSeconds: atSeconds,
      authorId: 'me',
      authorName: 'Ari Vance',
      crew: CrewIdentity.forUserId('me'),
      kind: kind,
      circleId: state.activeCircleId,
      text: text,
      emoji: emoji,
      voiceDurationSeconds: voiceDurationSeconds,
    );
    final existing = state.echoesBySong[songId] ?? const <EchoMarker>[];
    final nextMap = {
      ...state.echoesBySong,
      songId: [...existing, marker],
    };
    state = state.copyWith(
      echoesBySong: nextMap,
      activeEchoPreview: marker,
      echoBurstCount: state.echoBurstCount + 1,
      notice: 'Pinned Echo at ${formatTrackSeconds(atSeconds)}',
    );
    unawaited(ref.read(supabaseBackendProvider).syncEcho(marker));
  }

  /// Dismisses active Echo preview overlay.
  void dismissEchoPreview() {
    state = state.copyWith(clearEchoPreview: true);
  }

  /// Sets ephemeral notice toast message.
  void notify(String message) {
    state = state.copyWith(notice: message);
  }

  /// Clears active notice toast message.
  void clearNotice() {
    state = state.copyWith(clearNotice: true);
  }
}
