import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vox_motion/src/motion_level.dart';
import 'package:vox_motion/src/tokens.dart';

/// Current frame output of [BeatClock].
@immutable
class BeatFrame {
  /// Creates a [BeatFrame].
  const new({
    required this.beat,
    required this.bass,
    required this.energy,
    required this.beatCount,
  });

  /// Resting zero-pulse frame used when paused or below `CalmLevel.full`.
  static const BeatFrame zero = BeatFrame(
    beat: 0,
    bass: 0,
    energy: 0.5,
    beatCount: 0,
  );

  /// Kick pulse envelope (`0..1`), rate-limited to <= 2.5 Hz.
  final double beat;

  /// Half-time bass swell (`0..1`).
  final double bass;

  /// Combined track + mood energy (`0..1`).
  final double energy;

  /// Monotonic beat counter for discrete beat listeners.
  final int beatCount;

  /// Scale multiplier capped at +2% (`1.0..1.02`).
  double get scale => 1.0 + beat * BeatMath.maxScaleBoost;

  /// Ring thickness multiplier capped at +6% (`1.0..1.06`).
  double get ringThicknessScale => 1.0 + bass * BeatMath.maxRingThicknessBoost;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BeatFrame &&
          other.beat == beat &&
          other.bass == bass &&
          other.energy == energy &&
          other.beatCount == beatCount;

  @override
  int get hashCode => Object.hash(beat, bass, energy, beatCount);
}

/// Input parameters driving [BeatClock].
@immutable
class BeatSourceState {
  /// Creates a [BeatSourceState].
  const new({
    required this.bpm,
    required this.playing,
    this.seed = 0,
    this.scrubbing = false,
  });

  /// Default idle state.
  static const BeatSourceState idle = BeatSourceState(bpm: 118, playing: false);

  /// Beats per minute of the active track.
  final int bpm;

  /// Whether audio is currently playing.
  final bool playing;

  /// Deterministic seed from track id.
  final int seed;

  /// When true, BeatClock halves effective tempo while the user scrubs.
  final bool scrubbing;

  /// Returns a copy with updated fields.
  BeatSourceState copyWith({
    int? bpm,
    bool? playing,
    int? seed,
    bool? scrubbing,
  }) {
    return BeatSourceState(
      bpm: bpm ?? this.bpm,
      playing: playing ?? this.playing,
      seed: seed ?? this.seed,
      scrubbing: scrubbing ?? this.scrubbing,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BeatSourceState &&
          other.bpm == bpm &&
          other.playing == playing &&
          other.seed == seed &&
          other.scrubbing == scrubbing;

  @override
  int get hashCode => Object.hash(bpm, playing, seed, scrubbing);
}

/// `Ticker` + `ValueNotifier<BeatFrame>` driving beat-synced ambient widgets
/// without triggering parent widget rebuilds on every frame.
class BeatClock extends ValueNotifier<BeatFrame> {
  /// Creates a [BeatClock] bound to a [TickerProvider].
  new({required TickerProvider vsync}) : super(BeatFrame.zero) {
    _ticker = vsync.createTicker(_onTick);
  }

  late final Ticker _ticker;
  int _bpm = 118;
  bool _playing = false;
  bool _enabled = true;
  bool _scrubbing = false;
  int _seed = 0;
  double _moodEnergy = 0.5;
  int _lastQuantized = -1;

  /// Updates live playback and motion inputs.
  void update({
    required int bpm,
    required bool playing,
    required bool enabled,
    required double moodEnergy,
    int seed = 0,
    bool scrubbing = false,
  }) {
    _bpm = bpm;
    _playing = playing;
    _enabled = enabled;
    _moodEnergy = moodEnergy;
    _seed = seed;
    _scrubbing = scrubbing;

    final shouldRun = _enabled && _playing && _bpm > 0;
    if (shouldRun && !_ticker.isActive) {
      _lastQuantized = -1;
      _ticker.start();
    } else if (!shouldRun) {
      if (_ticker.isActive) _ticker.stop();
      if (value != BeatFrame.zero) {
        value = BeatFrame.zero;
      }
    }
  }

  void _onTick(Duration elapsed) {
    final effectiveBpm = _scrubbing ? (_bpm / 2).round() : _bpm;
    final div = BeatMath.safeBeatDivisor(effectiveBpm);
    final pos = BeatMath.beatAt(effectiveBpm, elapsed);
    final phase = ((pos.count % div) + pos.phase) / div;

    final trackEnergy = BeatMath.songEnergy(_bpm, seed: _seed);
    final energy = (trackEnergy * 0.7 + _moodEnergy * 0.3).clamp(0.0, 1.0);
    final beat = BeatMath.pulse(phase) * (0.45 + energy * 0.55);
    final bass =
        BeatMath.pulse(
          BeatMath.beatAt((effectiveBpm / 2).round(), elapsed).phase,
        ) *
        (0.35 + energy * 0.65);

    final quantized = (beat * 100).round();
    final beatCount = pos.count ~/ div;
    if (quantized != _lastQuantized || beatCount != value.beatCount) {
      _lastQuantized = quantized;
      value = BeatFrame(
        beat: beat,
        bass: bass,
        energy: energy,
        beatCount: beatCount,
      );
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// Riverpod provider holding the active track BPM/playing state for [BeatClockScope].
final beatSourceProvider =
    NotifierProvider<BeatSourceNotifier, BeatSourceState>(
      BeatSourceNotifier.new,
    );

/// Updates [BeatSourceState] from player controllers or demos.
class BeatSourceNotifier extends Notifier<BeatSourceState> {
  @override
  BeatSourceState build() => BeatSourceState.idle;

  /// Sets the active track [bpm], [playing], and optional [seed].
  void setTrack({required int bpm, required bool playing, int seed = 0}) {
    state = state.copyWith(bpm: bpm, playing: playing, seed: seed);
  }

  /// Sets whether the user is currently scrubbing a waveform.
  void setScrubbing(bool scrubbing) {
    if (state.scrubbing == scrubbing) return;
    state = state.copyWith(scrubbing: scrubbing);
  }
}

/// Inherited bridge providing the active [ValueNotifier<BeatFrame>] to ambient widgets.
class BeatClockScope extends ConsumerStatefulWidget {
  /// Creates a [BeatClockScope].
  const new({required this.child, super.key});

  /// Descendant tree that may read [BeatClockScope.maybeOf].
  final Widget child;

  /// Looks up the nearest [BeatClock] `ValueListenable`.
  static BeatClock? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_InheritedBeatClock>()
        ?.clock;
  }

  @override
  ConsumerState<BeatClockScope> createState() => _BeatClockScopeState();
}

class _BeatClockScopeState extends ConsumerState<BeatClockScope>
    with SingleTickerProviderStateMixin {
  late final BeatClock _clock;

  @override
  void initState() {
    super.initState();
    _clock = BeatClock(vsync: this);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    final source = ref.watch(beatSourceProvider);

    _clock.update(
      bpm: source.bpm,
      playing: source.playing,
      enabled: motion.isFull,
      moodEnergy: motion.mood.x,
      seed: source.seed,
      scrubbing: source.scrubbing,
    );

    return _InheritedBeatClock(clock: _clock, child: widget.child);
  }
}

class _InheritedBeatClock extends InheritedWidget {
  const new({required this.clock, required super.child});

  final BeatClock clock;

  @override
  bool updateShouldNotify(_InheritedBeatClock oldWidget) =>
      oldWidget.clock != clock;
}
