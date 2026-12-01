import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Recorded frame duration sample inside a rolling evaluation window.
class FrameSample {
  /// Creates a [FrameSample].
  const new({required this.timestamp, required this.totalDuration});

  /// Monotonic timestamp when the frame completed.
  final Duration timestamp;

  /// Combined build + raster span of the frame.
  final Duration totalDuration;
}

/// Pure rolling-window jank evaluator for `FrameBudgetMonitor`.
///
/// Tracks frames over [window] (default 5s). If more than [jankRatioThreshold]
/// (default 10%) of frames exceed [frameBudget] (default 16.67ms) once at least
/// [minSamples] frames are collected, `recordSample` returns `true` on downgrade.
class FrameBudgetTracker {
  /// Creates a [FrameBudgetTracker].
  new({
    this.window = const Duration(seconds: 5),
    this.frameBudget = const Duration(microseconds: 16670),
    this.jankRatioThreshold = 0.10,
    this.minSamples = 30,
  });

  /// Rolling time window for evaluating jank.
  final Duration window;

  /// Maximum duration considered non-janky (16.67ms for 60Hz).
  final Duration frameBudget;

  /// Ratio of janky frames that triggers a downgrade (`0.10` = 10%).
  final double jankRatioThreshold;

  /// Minimum frames required in the window before downgrading.
  final int minSamples;

  final ListQueue<FrameSample> _samples = ListQueue<FrameSample>();
  bool _downgraded = false;

  /// Whether the tracker has triggered an automatic downgrade to Gentle.
  bool get isDowngraded => _downgraded;

  /// Number of frame samples currently in the rolling 5s window.
  int get sampleCount => _samples.length;

  /// Current fraction of janky frames (`0.0..1.0`) in the active window.
  double get jankRatio {
    if (_samples.isEmpty) return 0;
    var janky = 0;
    for (final s in _samples) {
      if (s.totalDuration > frameBudget) janky++;
    }
    return janky / _samples.length;
  }

  /// Adds a frame sample and returns `true` only on the transition into downgraded state.
  bool recordSample({
    required Duration timestamp,
    required Duration totalDuration,
  }) {
    _samples.addLast(
      FrameSample(timestamp: timestamp, totalDuration: totalDuration),
    );
    final cutoff = timestamp - window;
    while (_samples.isNotEmpty && _samples.first.timestamp < cutoff) {
      _samples.removeFirst();
    }

    if (_downgraded || _samples.length < minSamples) {
      return false;
    }

    if (jankRatio > jankRatioThreshold) {
      _downgraded = true;
      return true;
    }
    return false;
  }

  /// Resets the downgraded flag and clears buffered samples when the user re-enables Full.
  void reset() {
    _samples.clear();
    _downgraded = false;
  }
}

/// Snapshot exposed by [FrameBudgetMonitor].
@immutable
class FrameBudgetStatus {
  /// Creates a [FrameBudgetStatus].
  const new({
    required this.isDowngraded,
    required this.showOneTimeNotice,
    required this.jankRatio,
    required this.sampleCount,
  });

  /// Initial healthy status.
  static const FrameBudgetStatus initial = FrameBudgetStatus(
    isDowngraded: false,
    showOneTimeNotice: false,
    jankRatio: 0,
    sampleCount: 0,
  );

  /// True when frame jank forced a drop from Full to Gentle.
  final bool isDowngraded;

  /// True until the UI acknowledges/dismisses the one-time notice.
  final bool showOneTimeNotice;

  /// Rolling 5s jank ratio (`0..1`).
  final double jankRatio;

  /// Number of frames in the rolling 5s window.
  final int sampleCount;

  /// Returns a copy with updated fields.
  FrameBudgetStatus copyWith({
    bool? isDowngraded,
    bool? showOneTimeNotice,
    double? jankRatio,
    int? sampleCount,
  }) {
    return FrameBudgetStatus(
      isDowngraded: isDowngraded ?? this.isDowngraded,
      showOneTimeNotice: showOneTimeNotice ?? this.showOneTimeNotice,
      jankRatio: jankRatio ?? this.jankRatio,
      sampleCount: sampleCount ?? this.sampleCount,
    );
  }
}

/// Monitors real frame timings via `SchedulerBinding.addTimingsCallback` and
/// automatically drops `Full` motion to `Gentle` if >10% of frames jank over 5s.
class FrameBudgetMonitor extends ValueNotifier<FrameBudgetStatus> {
  /// Creates a [FrameBudgetMonitor].
  new({FrameBudgetTracker? tracker})
    : _tracker = tracker ?? FrameBudgetTracker(),
      super(FrameBudgetStatus.initial);

  final FrameBudgetTracker _tracker;
  bool _attached = false;
  bool _noticeShownForCurrentSession = false;

  /// Starts listening to `SchedulerBinding.addTimingsCallback`.
  void start() {
    if (_attached) return;
    _attached = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
  }

  /// Stops listening to frame timings.
  void stop() {
    if (!_attached) return;
    _attached = false;
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final timing in timings) {
      final timestamp = Duration(
        microseconds: timing.timestampInMicroseconds(
          ui.FramePhase.rasterFinish,
        ),
      );
      recordFrame(timestamp: timestamp, totalDuration: timing.totalSpan);
    }
  }

  /// Records a single frame timing (also usable in tests without platform timings).
  void recordFrame({
    required Duration timestamp,
    required Duration totalDuration,
  }) {
    final transitioned = _tracker.recordSample(
      timestamp: timestamp,
      totalDuration: totalDuration,
    );
    if (transitioned) {
      final shouldShowNotice = !_noticeShownForCurrentSession;
      _noticeShownForCurrentSession = true;
      value = FrameBudgetStatus(
        isDowngraded: true,
        showOneTimeNotice: shouldShowNotice,
        jankRatio: _tracker.jankRatio,
        sampleCount: _tracker.sampleCount,
      );
    }
  }

  /// Marks the one-time auto-drop notice as dismissed.
  void dismissNotice() {
    if (!value.showOneTimeNotice) return;
    value = value.copyWith(showOneTimeNotice: false);
  }

  /// Clears the auto-drop lock so the user can re-enable Full motion.
  void reEnableFull() {
    _tracker.reset();
    value = FrameBudgetStatus.initial;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
