import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vox_motion/src/frame_budget_monitor.dart';
import 'package:vox_motion/src/tokens.dart';

/// Abstraction over battery saver / low-power status for testability.
abstract interface class BatteryPowerSource {
  /// Returns whether battery saver / low-power mode is currently active.
  Future<bool> isInBatterySaveMode();

  /// Stream of battery state changes to trigger low-power re-checks.
  Stream<void> get onPowerStateChanged;
}

/// Production [BatteryPowerSource] backed by `battery_plus`.
class BatteryPlusPowerSource implements BatteryPowerSource {
  /// Creates a [BatteryPlusPowerSource].
  new([Battery? battery]) : _battery = battery ?? Battery();

  final Battery _battery;
  bool _channelSupported = true;

  @override
  Future<bool> isInBatterySaveMode() async {
    try {
      final result = await _battery.isInBatterySaveMode;
      _channelSupported = true;
      return result;
    } on MissingPluginException {
      _channelSupported = false;
      return false;
    } on Exception {
      return false;
    }
  }

  @override
  Stream<void> get onPowerStateChanged => _channelSupported
      ? _battery.onBatteryStateChanged.handleError((_) {})
      : const Stream<void>.empty();
}

/// Complete motion configuration state resolved through [MotionLevelNotifier].
@immutable
class MotionLevelState {
  /// Creates a [MotionLevelState].
  const new({
    required this.userCalm,
    required this.osDisableAnimations,
    required this.batteryLowPower,
    required this.userLowPowerOverride,
    required this.focusFlow,
    required this.frameBudgetDowngraded,
    required this.frameBudgetNoticePending,
    required this.mood,
  });

  /// Default initial state: Full motion, balanced mood.
  static const MotionLevelState initial = MotionLevelState(
    userCalm: CalmLevel.full,
    osDisableAnimations: false,
    batteryLowPower: false,
    userLowPowerOverride: false,
    focusFlow: false,
    frameBudgetDowngraded: false,
    frameBudgetNoticePending: false,
    mood: MoodPoint(x: 0.62, y: 0.38),
  );

  /// User's chosen Calm Switch tier.
  final CalmLevel userCalm;

  /// System `MediaQuery.disableAnimations` flag.
  final bool osDisableAnimations;

  /// System `battery_plus` battery-save state.
  final bool batteryLowPower;

  /// Manual Low Power toggle in Settings.
  final bool userLowPowerOverride;

  /// User Focus Flow toggle.
  final bool focusFlow;

  /// Whether [FrameBudgetMonitor] dropped Full to Gentle.
  final bool frameBudgetDowngraded;

  /// True once when [FrameBudgetMonitor] triggers a drop until dismissed.
  final bool frameBudgetNoticePending;

  /// Active Mood Compass coordinates.
  final MoodPoint mood;

  /// Whether low-power mode is active from either `battery_plus` or Settings.
  bool get lowPower => batteryLowPower || userLowPowerOverride;

  /// Effective motion tier: strictest of user choice and active constraints wins.
  CalmLevel get effectiveLevel {
    var result = userCalm;
    if (osDisableAnimations) {
      result = stricterCalmLevel(result, CalmLevel.still);
    }
    if (lowPower || focusFlow || frameBudgetDowngraded) {
      result = stricterCalmLevel(result, CalmLevel.gentle);
    }
    return result;
  }

  /// Reason why [effectiveLevel] is stricter than [userCalm], or `null` if unchanged.
  MotionConstraintReason? get constraintReason {
    if (effectiveLevel == userCalm) return null;
    if (osDisableAnimations && userCalm != CalmLevel.still) {
      return MotionConstraintReason.osReduceMotion;
    }
    if (lowPower && userCalm == CalmLevel.full) {
      return MotionConstraintReason.lowPower;
    }
    if (focusFlow && userCalm == CalmLevel.full) {
      return MotionConstraintReason.focusFlow;
    }
    if (frameBudgetDowngraded && userCalm == CalmLevel.full) {
      return MotionConstraintReason.frameBudget;
    }
    return null;
  }

  /// True when ambient / BeatClock-driven motion is permitted.
  bool get isFull => effectiveLevel == CalmLevel.full;

  /// True when functional transitions remain but beat pulses/trails are off.
  bool get isGentle => effectiveLevel == CalmLevel.gentle;

  /// True when all spatial motion must collapse to simple fades.
  bool get isStill => effectiveLevel == CalmLevel.still;

  /// Duration scaled by active [effectiveLevel] and [mood].
  Duration duration(Duration base) {
    if (isStill) {
      return base < const Duration(milliseconds: 200)
          ? base
          : const Duration(milliseconds: 200);
    }
    return Duration(
      milliseconds: (base.inMilliseconds * mood.tempoMultiplier).round(),
    );
  }

  /// Returns a copy with updated fields.
  MotionLevelState copyWith({
    CalmLevel? userCalm,
    bool? osDisableAnimations,
    bool? batteryLowPower,
    bool? userLowPowerOverride,
    bool? focusFlow,
    bool? frameBudgetDowngraded,
    bool? frameBudgetNoticePending,
    MoodPoint? mood,
  }) {
    return MotionLevelState(
      userCalm: userCalm ?? this.userCalm,
      osDisableAnimations: osDisableAnimations ?? this.osDisableAnimations,
      batteryLowPower: batteryLowPower ?? this.batteryLowPower,
      userLowPowerOverride: userLowPowerOverride ?? this.userLowPowerOverride,
      focusFlow: focusFlow ?? this.focusFlow,
      frameBudgetDowngraded:
          frameBudgetDowngraded ?? this.frameBudgetDowngraded,
      frameBudgetNoticePending:
          frameBudgetNoticePending ?? this.frameBudgetNoticePending,
      mood: mood ?? this.mood,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MotionLevelState &&
          other.userCalm == userCalm &&
          other.osDisableAnimations == osDisableAnimations &&
          other.batteryLowPower == batteryLowPower &&
          other.userLowPowerOverride == userLowPowerOverride &&
          other.focusFlow == focusFlow &&
          other.frameBudgetDowngraded == frameBudgetDowngraded &&
          other.frameBudgetNoticePending == frameBudgetNoticePending &&
          other.mood == mood;

  @override
  int get hashCode => Object.hash(
    userCalm,
    osDisableAnimations,
    batteryLowPower,
    userLowPowerOverride,
    focusFlow,
    frameBudgetDowngraded,
    frameBudgetNoticePending,
    mood,
  );
}

/// Injectable [BatteryPowerSource] provider.
final batteryPowerSourceProvider = Provider<BatteryPowerSource>(
  (ref) => BatteryPlusPowerSource(),
);

/// Shared [FrameBudgetMonitor] instance provider.
final frameBudgetMonitorProvider = Provider<FrameBudgetMonitor>((ref) {
  final monitor = FrameBudgetMonitor();
  ref.onDispose(monitor.dispose);
  return monitor;
});

/// Single source-of-truth Riverpod provider for Vox Motion level across the app.
final motionLevelProvider =
    NotifierProvider<MotionLevelNotifier, MotionLevelState>(
      MotionLevelNotifier.new,
    );

/// Coordinates user Calm Switch, OS reduce-motion, `battery_plus`, Focus Flow, and [FrameBudgetMonitor].
class MotionLevelNotifier extends Notifier<MotionLevelState> {
  StreamSubscription<void>? _batterySub;
  VoidCallback? _budgetListener;

  @override
  MotionLevelState build() {
    final battery = ref.watch(batteryPowerSourceProvider);
    final monitor = ref.watch(frameBudgetMonitorProvider);

    unawaited(_initBattery(battery));

    _budgetListener = () {
      final status = monitor.value;
      if (state.frameBudgetDowngraded != status.isDowngraded ||
          state.frameBudgetNoticePending != status.showOneTimeNotice) {
        state = state.copyWith(
          frameBudgetDowngraded: status.isDowngraded,
          frameBudgetNoticePending: status.showOneTimeNotice,
        );
      }
    };
    monitor.addListener(_budgetListener!);

    ref.onDispose(() {
      unawaited(_batterySub?.cancel());
      if (_budgetListener != null) {
        monitor.removeListener(_budgetListener!);
      }
    });

    return MotionLevelState.initial;
  }

  Future<void> _initBattery(BatteryPowerSource battery) async {
    await _refreshBattery(battery);
    if (!ref.mounted) return;
    _batterySub = battery.onPowerStateChanged.listen(
      (_) => unawaited(_refreshBattery(battery)),
      onError: (_) {},
    );
  }

  Future<void> _refreshBattery(BatteryPowerSource battery) async {
    final saveMode = await battery.isInBatterySaveMode();
    if (ref.mounted && saveMode != state.batteryLowPower) {
      state = state.copyWith(batteryLowPower: saveMode);
    }
  }

  /// Updates the user's Calm Switch choice (`Full`, `Gentle`, or `Still`).
  void setUserCalm(CalmLevel level) {
    if (level == CalmLevel.full && state.frameBudgetDowngraded) {
      ref.read(frameBudgetMonitorProvider).reEnableFull();
    }
    state = state.copyWith(userCalm: level);
  }

  /// Syncs `MediaQuery.disableAnimations` from the widget tree.
  void syncOsDisableAnimations(bool disableAnimations) {
    if (state.osDisableAnimations == disableAnimations) return;
    state = state.copyWith(osDisableAnimations: disableAnimations);
  }

  /// Updates the manual Low Power toggle from Settings.
  void setUserLowPower(bool enabled) {
    state = state.copyWith(userLowPowerOverride: enabled);
  }

  /// Updates Focus Flow mode.
  void setFocusFlow(bool enabled) {
    state = state.copyWith(focusFlow: enabled);
  }

  /// Updates the Mood Compass coordinate.
  void setMood(MoodPoint mood) {
    state = state.copyWith(mood: mood);
  }

  /// Dismisses the one-time frame-budget notice.
  void dismissFrameBudgetNotice() {
    ref.read(frameBudgetMonitorProvider).dismissNotice();
    state = state.copyWith(frameBudgetNoticePending: false);
  }

  /// Re-enables Full motion after an automatic frame-budget downgrade.
  void reEnableFullMotion() {
    ref.read(frameBudgetMonitorProvider).reEnableFull();
    state = state.copyWith(
      userCalm: CalmLevel.full,
      frameBudgetDowngraded: false,
      frameBudgetNoticePending: false,
    );
  }
}

/// Syncs `MediaQuery.disableAnimationsOf(context)` and [FrameBudgetMonitor] lifecycle.
class VoxMotionObserver extends ConsumerStatefulWidget {
  /// Creates a [VoxMotionObserver].
  const new({required this.child, super.key});

  /// Subtree to observe.
  final Widget child;

  @override
  ConsumerState<VoxMotionObserver> createState() => _VoxMotionObserverState();
}

class _VoxMotionObserverState extends ConsumerState<VoxMotionObserver> {
  @override
  void initState() {
    super.initState();
    ref.read(frameBudgetMonitorProvider).start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disable = MediaQuery.disableAnimationsOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(motionLevelProvider.notifier).syncOsDisableAnimations(disable);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
