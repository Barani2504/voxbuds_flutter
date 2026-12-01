import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';
import 'package:voxbuds/core/theme/vox_colors.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/echo_marker.dart';

/// Waveform scrubber with pinned circle [EchoMarker] pins in author crew colors.
///
/// Tap or drag to seek; marks active scrubbing via [onScrubChanged] so `BeatClock`
/// halves tempo while dragging. Respects `MotionLevel` (`Still` drops scrub flare).
class ScrubWave extends ConsumerStatefulWidget {
  /// Creates a [ScrubWave].
  const new({
    required this.progress,
    required this.durationSeconds,
    required this.playing,
    required this.seed,
    required this.echoes,
    required this.onSeek,
    required this.onScrubChanged,
    super.key,
    this.activeBarColor,
    this.inactiveBarColor,
    this.onTapEcho,
  });

  /// Normalized playhead (`0.0..1.0`).
  final double progress;

  /// Track duration in seconds for converting [EchoMarker.atSeconds] to fraction.
  final int durationSeconds;

  /// Whether track is playing.
  final bool playing;

  /// Deterministic bar height seed per song.
  final int seed;

  /// Visible Echo markers pinned to timestamps inside the active circle.
  final List<EchoMarker> echoes;

  /// Fired when user taps or drags to a new normalized position.
  final ValueChanged<double> onSeek;

  /// Fired with `true` on scrub start and `false` on scrub end.
  final ValueChanged<bool> onScrubChanged;

  /// Override color for played waveform bars.
  final Color? activeBarColor;

  /// Override color for unplayed waveform bars.
  final Color? inactiveBarColor;

  /// Optional tap handler when tapping an Echo marker pin.
  final ValueChanged<EchoMarker>? onTapEcho;

  @override
  ConsumerState<ScrubWave> createState() => _ScrubWaveState();
}

class _ScrubWaveState extends ConsumerState<ScrubWave> {
  static const int _barCount = 56;
  double? _dragProgress;

  List<double> get _heights => List<double>.generate(_barCount, (i) {
    final v =
        math.sin(i * 0.37 * widget.seed + widget.seed) *
        math.sin(i * 0.11 + widget.seed * 2);
    return 0.22 + v.abs() * 0.78;
  });

  double _fractionAt(double localX, double width) {
    if (width <= 0) return 0;
    return (localX / width).clamp(0.0, 0.999);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.voxColors;
    final type = context.voxType;
    final motion = ref.watch(motionLevelProvider);
    final effectiveProgress = _dragProgress ?? widget.progress;
    final restColor = widget.inactiveBarColor ?? colors.line;

    return Semantics(
      slider: true,
      label: 'Track scrubber',
      value: '${(effectiveProgress * 100).round()} percent',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final bars = _heights;
          final headIndex = (effectiveProgress * _barCount).floor();

          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) {
              final next = _fractionAt(details.localPosition.dx, width);
              setState(() => _dragProgress = next);
              widget.onScrubChanged(true);
              widget.onSeek(next);
              unawaited(HapticFeedback.selectionClick());
            },
            onHorizontalDragUpdate: (details) {
              final next = _fractionAt(details.localPosition.dx, width);
              setState(() => _dragProgress = next);
              widget.onSeek(next);
            },
            onHorizontalDragEnd: (_) {
              setState(() => _dragProgress = null);
              widget.onScrubChanged(false);
            },
            onHorizontalDragCancel: () {
              setState(() => _dragProgress = null);
              widget.onScrubChanged(false);
            },
            onTapDown: (details) {
              widget.onSeek(_fractionAt(details.localPosition.dx, width));
            },
            child: SizedBox(
              height: 68,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        for (var i = 0; i < _barCount; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 0.75,
                              ),
                              child: AnimatedContainer(
                                duration: motion.isStill
                                    ? Duration.zero
                                    : const Duration(milliseconds: 90),
                                height:
                                    44 *
                                    bars[i] *
                                    (_dragProgress != null &&
                                            (i - headIndex).abs() < 3 &&
                                            !motion.isStill
                                        ? 1.15
                                        : 1.0),
                                decoration: BoxDecoration(
                                  gradient: i <= headIndex
                                      ? const LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: VoxPalette.auroraCyanStops,
                                        )
                                      : null,
                                  color: i <= headIndex ? null : restColor,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.durationSeconds > 0)
                    for (final echo in widget.echoes)
                      Positioned(
                        left:
                            ((echo.atSeconds / widget.durationSeconds).clamp(
                                  0.04,
                                  0.96,
                                ) *
                                width) -
                            12,
                        top: 0,
                        child: GestureDetector(
                          onTap: () => widget.onTapEcho?.call(echo),
                          child: Semantics(
                            button: true,
                            label:
                                'Echo by ${echo.authorName}: ${echo.summary}',
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                gradient: echo.crew.gradient,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: colors.raised,
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: echo.crew.color.withValues(
                                      alpha: 0.45,
                                    ),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                echo.kind == EchoKind.emoji
                                    ? (echo.emoji ?? '✨')
                                    : echo.crew.letterCode,
                                style: type.caption.copyWith(
                                  fontSize: 11,
                                  color: echo.crew.contrastLabel,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
