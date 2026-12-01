import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vox_motion/vox_motion.dart';

class _FakeBatterySource implements BatteryPowerSource {
  bool saveMode = false;
  final StreamController<void> _controller = StreamController<void>.broadcast();

  @override
  Future<bool> isInBatterySaveMode() async => saveMode;

  @override
  Stream<void> get onPowerStateChanged => _controller.stream;

  void emitChanged({required bool saveMode}) {
    this.saveMode = saveMode;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}

void main() {
  group('BeatMath', () {
    test('safeBeatDivisor caps pulse rate at or below 2.5 Hz', () {
      expect(BeatMath.safeBeatDivisor(120), 1);
      expect(BeatMath.safeBeatDivisor(150), 1);
      expect(BeatMath.safeBeatDivisor(160), 2);
      expect(BeatMath.safeBeatDivisor(200), 2);
    });

    test('pulse starts at 1.0 and decays monotonically to 0.0', () {
      expect(BeatMath.pulse(0), 1.0);
      expect(BeatMath.pulse(0.5), closeTo(0.125, 0.0001));
      expect(BeatMath.pulse(1), 0.0);
    });

    test('songEnergy clamps between 0.1 and 1.0', () {
      expect(BeatMath.songEnergy(40), greaterThanOrEqualTo(0.1));
      expect(BeatMath.songEnergy(220), lessThanOrEqualTo(1.0));
    });

    test('BeatFrame caps scale boost at 2% and ring thickness at 6%', () {
      const maxFrame = BeatFrame(beat: 1, bass: 1, energy: 1, beatCount: 1);
      expect(maxFrame.scale, closeTo(1.02, 0.0001));
      expect(maxFrame.ringThicknessScale, closeTo(1.06, 0.0001));
    });
  });

  group('MoodPoint and moodRampColor', () {
    test('MoodPoint computes labels and tempo multipliers', () {
      const calm = MoodPoint(x: 0.1, y: 0.5);
      const hot = MoodPoint(x: 0.9, y: 0.9);
      expect(calm.tempoMultiplier, greaterThan(hot.tempoMultiplier));
      expect(calm.label, 'Mellow');
      expect(hot.label, 'Euphoric');
    });

    test('moodRampColor maps Lagoon -> Marigold -> Persimmon', () {
      final calm = moodRampColor(const MoodPoint(x: 0, y: 0.5));
      final hot = moodRampColor(const MoodPoint(x: 1, y: 0.5));
      expect(calm, isNot(hot));
      expect(calm.g, greaterThan(calm.r));
      expect(hot.r, greaterThan(hot.b));
    });
  });

  group('FrameBudgetTracker & FrameBudgetMonitor', () {
    test('does not downgrade before minSamples are collected', () {
      final tracker = FrameBudgetTracker();
      for (var i = 0; i < 20; i++) {
        final dropped = tracker.recordSample(
          timestamp: Duration(milliseconds: i * 16),
          totalDuration: const Duration(milliseconds: 28),
        );
        expect(dropped, isFalse);
      }
      expect(tracker.isDowngraded, isFalse);
    });

    test('downgrades when >10% of frames jank over a 5s window', () {
      final monitor = FrameBudgetMonitor();
      addTearDown(monitor.dispose);

      for (var i = 0; i < 36; i++) {
        monitor.recordFrame(
          timestamp: Duration(milliseconds: i * 100),
          totalDuration: Duration(milliseconds: i < 5 ? 25 : 8),
        );
      }

      expect(monitor.value.isDowngraded, isTrue);
      expect(monitor.value.showOneTimeNotice, isTrue);

      monitor.dismissNotice();
      expect(monitor.value.showOneTimeNotice, isFalse);
      expect(monitor.value.isDowngraded, isTrue);

      monitor.reEnableFull();
      expect(monitor.value.isDowngraded, isFalse);
    });

    test('evicts samples older than 5s so brief old spikes do not trigger', () {
      final tracker = FrameBudgetTracker();
      for (var i = 0; i < 10; i++) {
        tracker.recordSample(
          timestamp: Duration(milliseconds: i * 50),
          totalDuration: const Duration(milliseconds: 30),
        );
      }
      // 6 seconds later, 30 smooth frames arrive: old jank is outside the 5s window.
      for (var i = 0; i < 30; i++) {
        final dropped = tracker.recordSample(
          timestamp: Duration(milliseconds: 6000 + i * 16),
          totalDuration: const Duration(milliseconds: 8),
        );
        expect(dropped, isFalse);
      }
      expect(tracker.isDowngraded, isFalse);
    });
  });

  group('MotionLevelNotifier', () {
    test(
      'stricter constraint always wins across OS, battery, Focus, and budget',
      () async {
        final fakeBattery = _FakeBatterySource();
        addTearDown(fakeBattery.dispose);

        final container = ProviderContainer(
          overrides: [
            batteryPowerSourceProvider.overrideWithValue(fakeBattery),
          ],
        );
        addTearDown(container.dispose);

        final notifier = container.read(motionLevelProvider.notifier);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(
          container.read(motionLevelProvider).effectiveLevel,
          CalmLevel.full,
        );

        notifier.setFocusFlow(true);
        expect(
          container.read(motionLevelProvider).effectiveLevel,
          CalmLevel.gentle,
        );
        expect(
          container.read(motionLevelProvider).constraintReason,
          MotionConstraintReason.focusFlow,
        );

        notifier.syncOsDisableAnimations(true);
        expect(
          container.read(motionLevelProvider).effectiveLevel,
          CalmLevel.still,
        );
        expect(
          container.read(motionLevelProvider).constraintReason,
          MotionConstraintReason.osReduceMotion,
        );

        notifier
          ..syncOsDisableAnimations(false)
          ..setFocusFlow(false);
        fakeBattery.emitChanged(saveMode: true);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(
          container.read(motionLevelProvider).effectiveLevel,
          CalmLevel.gentle,
        );
        expect(
          container.read(motionLevelProvider).constraintReason,
          MotionConstraintReason.lowPower,
        );
      },
    );

    test('FrameBudgetMonitor downgrade drops Full to Gentle and reEnableFull restores', () {
      final fakeBattery = _FakeBatterySource();
      addTearDown(fakeBattery.dispose);

      final container = ProviderContainer(
        overrides: [batteryPowerSourceProvider.overrideWithValue(fakeBattery)],
      );
      addTearDown(container.dispose);

      // Read provider first so listener attaches.
      container.read(motionLevelProvider);
      final monitor = container.read(frameBudgetMonitorProvider);

      for (var i = 0; i < 36; i++) {
        monitor.recordFrame(
          timestamp: Duration(milliseconds: i * 100),
          totalDuration: Duration(milliseconds: i % 4 == 0 ? 22 : 9),
        );
      }

      final downgraded = container.read(motionLevelProvider);
      expect(downgraded.effectiveLevel, CalmLevel.gentle);
      expect(downgraded.frameBudgetNoticePending, isTrue);
      expect(downgraded.constraintReason, MotionConstraintReason.frameBudget);

      container.read(motionLevelProvider.notifier).reEnableFullMotion();
      final restored = container.read(motionLevelProvider);
      expect(restored.effectiveLevel, CalmLevel.full);
      expect(restored.frameBudgetDowngraded, isFalse);
    });
  });
}
