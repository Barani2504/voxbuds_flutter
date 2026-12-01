import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';

void main() {
  runApp(const ProviderScope(child: VoxMotionExampleApp()));
}

/// Interactive demo app porting `vmDemo.frame` into `packages/vox_motion/example`
/// using the flat Listening Room palette (Day/Night, zero gradients/glass/shadows).
class VoxMotionExampleApp extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<VoxMotionExampleApp> createState() =>
      _VoxMotionExampleAppState();
}

class _VoxMotionExampleAppState extends ConsumerState<VoxMotionExampleApp> {
  ThemeMode _themeMode = ThemeMode.light;

  @override
  Widget build(BuildContext context) {
    final motion = ref.watch(motionLevelProvider);
    return VoxMotionObserver(
      child: BeatClockScope(
        child: MaterialApp(
          title: 'Vox Motion Demo',
          debugShowCheckedModeBanner: false,
          themeMode: _themeMode,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF2340F0),
              secondary: Color(0xFFFFB300),
              onSecondary: Color(0xFF15202E),
              error: Color(0xFFB8302A),
              surface: Color(0xFFF4F6F6),
              onSurface: Color(0xFF15202E),
              onSurfaceVariant: Color(0xFF5A6472),
              surfaceContainerHighest: Color(0xFFFAFBFB),
              outline: Color(0xFF77818E),
              outlineVariant: Color(0xFFC9D0D5),
            ),
            scaffoldBackgroundColor: const Color(0xFFE6E9EB),
            shadowColor: Colors.transparent,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF4A63FF),
              onPrimary: Colors.white,
              secondary: Color(0xFFFFB300),
              onSecondary: Color(0xFF15202E),
              error: Color(0xFFFF6B63),
              surface: Color(0xFF212B3A),
              onSurface: Color(0xFFE8ECF1),
              onSurfaceVariant: Color(0xFF98A3B3),
              surfaceContainerHighest: Color(0xFF2A3648),
              outline: Color(0xFF7D8C9F),
              outlineVariant: Color(0xFF364358),
            ),
            scaffoldBackgroundColor: const Color(0xFF18202C),
            shadowColor: Colors.transparent,
          ),
          builder: (context, child) {
            return DropLayer(child: child ?? const SizedBox.shrink());
          },
          home: _DemoHome(
            calmLevel: motion.effectiveLevel,
            isDark: _themeMode == ThemeMode.dark,
            onToggleTheme: () {
              setState(() {
                _themeMode = _themeMode == ThemeMode.dark
                    ? ThemeMode.light
                    : ThemeMode.dark;
              });
            },
          ),
        ),
      ),
    );
  }
}

enum _DemoFlow { moodPortal, dropSend, presence, calmBudget }

class _DemoHome extends ConsumerStatefulWidget {
  const new({
    required this.calmLevel,
    required this.isDark,
    required this.onToggleTheme,
  });

  final CalmLevel calmLevel;
  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  ConsumerState<_DemoHome> createState() => _DemoHomeState();
}

class _DemoHomeState extends ConsumerState<_DemoHome> {
  _DemoFlow _flow = _DemoFlow.moodPortal;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(beatSourceProvider.notifier).setTrack(bpm: 118, playing: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final beatSource = ref.watch(beatSourceProvider);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.surface,
        elevation: 0,
        title: const Text('Vox Motion Demo'),
        actions: [
          IconButton(
            tooltip: beatSource.playing ? 'Pause beat' : 'Play beat',
            onPressed: () {
              ref
                  .read(beatSourceProvider.notifier)
                  .setTrack(bpm: beatSource.bpm, playing: !beatSource.playing);
            },
            icon: Icon(beatSource.playing ? Icons.pause : Icons.play_arrow),
          ),
          IconButton(
            tooltip: widget.isDark ? 'Switch to Day' : 'Switch to Night',
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDark ? Icons.light_mode : Icons.dark_mode),
          ),
        ],
      ),
      body: Column(
        children: [
          ColoredBox(
            color: colors.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  for (final flow in _DemoFlow.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(_flowLabel(flow)),
                        selected: _flow == flow,
                        onSelected: (_) => setState(() => _flow = flow),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: colors.outlineVariant),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: switch (_flow) {
                _DemoFlow.moodPortal => const _MoodPortalDemo(),
                _DemoFlow.dropSend => const _DropSendDemo(),
                _DemoFlow.presence => const _PresenceDriftDemo(),
                _DemoFlow.calmBudget => const _CalmBudgetDemo(),
              },
            ),
          ),
        ],
      ),
    );
  }

  String _flowLabel(_DemoFlow flow) => switch (flow) {
    _DemoFlow.moodPortal => 'Mood & Portal',
    _DemoFlow.dropSend => 'Drop to Send',
    _DemoFlow.presence => 'Presence Drift',
    _DemoFlow.calmBudget => 'Calm & Budget',
  };
}

class _MoodPortalDemo extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final portalCardKey = GlobalKey();
    final notifier = ref.read(motionLevelProvider.notifier);

    const presets = <(String, MoodPoint)>[
      ('Calm Lagoon', MoodPoint(x: 0.12, y: 0.55)),
      ('Mid Marigold', MoodPoint.neutral),
      ('Hot Persimmon', MoodPoint(x: 0.9, y: 0.55)),
    ];

    return MoodMorphScope(
      builder: (context, moodColor, mood) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Mood-Morph (600ms flat ramp)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in presets)
                  OutlinedButton(
                    onPressed: () => notifier.setMood(preset.$2),
                    child: Text(preset.$1),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                border: Border.all(color: colors.outlineVariant),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: moodColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mood.label,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          'Tempo multiplier ${mood.tempoMultiplier.toStringAsFixed(2)}x',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Context Portal',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            InkWell(
              key: portalCardKey,
              onTap: () {
                showContextPortal(
                  context: context,
                  sourceKey: portalCardKey,
                  builder: (close) => Scaffold(
                    appBar: AppBar(
                      leading: IconButton(
                        icon: const Icon(Icons.keyboard_arrow_down),
                        onPressed: close,
                      ),
                      title: const Text('Midnight Frequencies'),
                    ),
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 180,
                            height: 180,
                            decoration: BoxDecoration(
                              color: moodColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text('Swipe down or tap back to fold home'),
                        ],
                      ),
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: moodColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Midnight Frequencies'),
                          Text('Tap to open Context Portal'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DropSendDemo extends ConsumerStatefulWidget {
  const new();

  @override
  ConsumerState<_DropSendDemo> createState() => _DropSendDemoState();
}

class _DropSendDemoState extends ConsumerState<_DropSendDemo> {
  final GlobalKey _composerKey = GlobalKey();
  EchoTickState _tickState = EchoTickState.read;
  int _burst = 0;
  int _droppedCount = 0;
  Timer? _tickTimer;

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }

  void _sendDrop() {
    final bus = ref.read(dropBusProvider);
    _tickTimer?.cancel();
    bus.launch(
      DropRequest(
        fromKey: bus.orbKey,
        toKey: _composerKey,
        color: const Color(0xFF1E9E9A),
        fromOrb: true,
        onLand: () {
          if (!mounted) return;
          setState(() {
            _droppedCount++;
            _tickState = EchoTickState.sending;
          });
          _tickTimer = Timer(const Duration(milliseconds: 500), () {
            if (!mounted) return;
            setState(() => _tickState = EchoTickState.sent);
          });
          Timer(const Duration(milliseconds: 1100), () {
            if (!mounted) return;
            setState(() => _tickState = EchoTickState.delivered);
          });
          Timer(const Duration(milliseconds: 1800), () {
            if (!mounted) return;
            setState(() => _tickState = EchoTickState.read);
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final bus = ref.watch(dropBusProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              key: bus.orbKey,
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.secondary,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(Icons.music_note, color: colors.onSecondary),
            ),
            FilledButton(onPressed: _sendDrop, child: const Text('Send song')),
          ],
        ),
        const SizedBox(height: 24),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: RingBurst(
                trigger: _burst,
                color: const Color(0xFF1E9E9A),
                radius: 18,
              ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Drops landed: $_droppedCount',
                      style: TextStyle(color: colors.onPrimary),
                    ),
                  ),
                  EchoTicks(
                    state: _tickState,
                    idleColor: colors.onPrimary.withValues(alpha: 0.75),
                    readColor: colors.secondary,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton(
            onPressed: () => setState(() => _burst++),
            child: const Text('Trigger Echo ring'),
          ),
        ),
        const SizedBox(height: 36),
        Container(
          key: _composerKey,
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
          ),
          alignment: Alignment.centerLeft,
          child: const Text('Composer landing zone'),
        ),
      ],
    );
  }
}

class _PresenceDriftDemo extends StatefulWidget {
  const new();

  @override
  State<_PresenceDriftDemo> createState() => _PresenceDriftDemoState();
}

class _PresenceDriftDemoState extends State<_PresenceDriftDemo> {
  final Map<int, int> _pulses = <int, int>{};
  int? _speaking;

  static const _crew = <(String, Color, PresenceGlyph)>[
    ('Ari Vance', Color(0xFF1E9E9A), PresenceGlyph.square),
    ('Maya Chen', Color(0xFFE8552B), PresenceGlyph.ring),
    ('Leo Okafor', Color(0xFF4FA3E0), PresenceGlyph.hexagon),
    ('Priya Nair', Color(0xFFF0A202), PresenceGlyph.diamond),
    ('Noor Haddad', Color(0xFFB05CC0), PresenceGlyph.star),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
          color: colors.surface,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < _crew.length; i++)
                PresenceOrb(
                  name: _crew[i].$1,
                  crewColor: _crew[i].$2,
                  labelColor: const Color(0xFF15202E),
                  glyph: _crew[i].$3,
                  seed: i,
                  leanRadians: i == 0 ? 0 : math.pi,
                  pulse: _pulses[i] ?? 0,
                  speaking: _speaking == i,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < _crew.length; i++)
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    _pulses[i] = (_pulses[i] ?? 0) + 1;
                    _speaking = i;
                  });
                },
                child: Text('Pulse ${_crew[i].$1.split(' ').first}'),
              ),
          ],
        ),
      ],
    );
  }
}

class _CalmBudgetDemo extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).colorScheme;
    final motion = ref.watch(motionLevelProvider);
    final monitor = ref.read(frameBudgetMonitorProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const CalmSwitch(),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          color: colors.surface,
          child: Row(
            children: [
              EqTyping(
                color: colors.primary,
                bpm: 118,
                semanticLabel: 'Maya is typing',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Effective level: ${motion.effectiveLevel.name}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () {
            // Simulate 36 frames with 20% janky (> 16.67ms) inside a 5s window.
            for (var i = 0; i < 36; i++) {
              monitor.recordFrame(
                timestamp: Duration(milliseconds: i * 100),
                totalDuration: Duration(milliseconds: i % 5 == 0 ? 24 : 8),
              );
            }
          },
          child: const Text('Simulate 20% frame jank (5s window)'),
        ),
      ],
    );
  }
}
