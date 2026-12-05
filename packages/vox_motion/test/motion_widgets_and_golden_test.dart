import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vox_motion/vox_motion.dart';

ThemeData _listeningRoomDayTheme() {
  return ThemeData(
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
  );
}

ThemeData _listeningRoomNightTheme() {
  return ThemeData(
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
  );
}

Widget _goldenShowcase() {
  return const Padding(
    padding: EdgeInsets.all(16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CalmSwitch(),
        SizedBox(height: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PresenceOrb(
              name: 'Maya Chen',
              crewColor: Color(0xFFE8552B),
              labelColor: Color(0xFF15202E),
              speaking: true,
              liveAmbientEnabled: false,
            ),
            SizedBox(width: 12),
            PresenceOrb(
              name: 'Leo Okafor',
              crewColor: Color(0xFF4FA3E0),
              labelColor: Color(0xFF15202E),
              glyph: PresenceGlyph.hexagon,
              liveAmbientEnabled: false,
            ),
            SizedBox(width: 16),
            EqTyping(
              color: Color(0xFF1E9E9A),
              bpm: 118,
              semanticLabel: 'Maya is typing',
            ),
            SizedBox(width: 16),
            EchoTicks(
              state: EchoTickState.read,
              idleColor: Color(0xFF5A6472),
              readColor: Color(0xFF1E9E9A),
            ),
          ],
        ),
      ],
    ),
  );
}

void main() {
  testWidgets(
    'CalmSwitch updates MotionLevel and displays OS reduce-motion reason',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: _listeningRoomDayTheme(),
            home: const Scaffold(
              body: Padding(padding: EdgeInsets.all(16), child: CalmSwitch()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Full'), findsOneWidget);
      expect(find.text('Gentle'), findsOneWidget);
      expect(find.text('Still'), findsOneWidget);

      await tester.tap(find.text('Gentle'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Transitions that explain what changed stay on'),
        findsOneWidget,
      );

      await tester.tap(find.text('Still'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Every transition is a simple fade'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'DropLayer invokes onLand immediately when Still mode is active',
    (tester) async {
      final fromKey = GlobalKey();
      final toKey = GlobalKey();
      var landed = false;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: _listeningRoomDayTheme(),
            home: DropLayer(
              child: Consumer(
                builder: (context, ref, _) {
                  return Scaffold(
                    body: Column(
                      children: [
                        SizedBox(key: fromKey, width: 40, height: 40),
                        SizedBox(key: toKey, width: 40, height: 40),
                        ElevatedButton(
                          onPressed: () {
                            ref
                                .read(motionLevelProvider.notifier)
                                .setUserCalm(CalmLevel.still);
                            ref
                                .read(dropBusProvider)
                                .launch(
                                  DropRequest(
                                    fromKey: fromKey,
                                    toKey: toKey,
                                    color: const Color(0xFF1E9E9A),
                                    onLand: () => landed = true,
                                  ),
                                );
                          },
                          child: const Text('Drop'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Drop'));
      await tester.pump();
      expect(landed, isTrue);
    },
  );

  testWidgets('DropLayer animates droplet and fires onLand on completion', (
    tester,
  ) async {
    final fromKey = GlobalKey();
    final toKey = GlobalKey();
    var landed = false;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _listeningRoomDayTheme(),
          home: DropLayer(
            child: Consumer(
              builder: (context, ref, _) {
                return Scaffold(
                  body: Column(
                    children: [
                      SizedBox(key: fromKey, width: 40, height: 40),
                      const SizedBox(height: 120),
                      SizedBox(key: toKey, width: 40, height: 40),
                      ElevatedButton(
                        onPressed: () {
                          ref
                              .read(dropBusProvider)
                              .launch(
                                DropRequest(
                                  fromKey: fromKey,
                                  toKey: toKey,
                                  color: const Color(0xFFE8552B),
                                  onLand: () => landed = true,
                                ),
                              );
                        },
                        child: const Text('Drop'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Drop'));
    await tester.pump();
    expect(landed, isFalse);

    await tester.pumpAndSettle();
    expect(landed, isTrue);
  });

  testWidgets('ContextPortal opens from source rect and closes on callback', (
    tester,
  ) async {
    final sourceKey = GlobalKey();

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _listeningRoomDayTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return Center(
                  child: GestureDetector(
                    key: sourceKey,
                    onTap: () {
                      showContextPortal(
                        context: context,
                        sourceKey: sourceKey,
                        builder: (close) => Scaffold(
                          body: Center(
                            child: TextButton(
                              onPressed: close,
                              child: const Text('Close Portal'),
                            ),
                          ),
                        ),
                      );
                    },
                    child: const SizedBox(
                      width: 120,
                      height: 64,
                      child: Text('Open Portal'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Portal'));
    await tester.pumpAndSettle();
    expect(find.text('Close Portal'), findsOneWidget);

    await tester.tap(find.text('Close Portal'));
    await tester.pumpAndSettle();
    expect(find.text('Close Portal'), findsNothing);
  });

  testWidgets('MoodMorphScope animates to target mood color', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _listeningRoomDayTheme(),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) {
                return MoodMorphScope(
                  builder: (context, color, mood) {
                    return Column(
                      children: [
                        Text(mood.label),
                        ElevatedButton(
                          onPressed: () {
                            ref
                                .read(motionLevelProvider.notifier)
                                .setMood(const MoodPoint(x: 0.95, y: 0.85));
                          },
                          child: const Text('Energize'),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.text('Steady'), findsOneWidget);
    await tester.tap(find.text('Energize'));
    await tester.pumpAndSettle();
    expect(find.text('Euphoric'), findsOneWidget);
  });

  testWidgets('Golden: key Vox Motion widgets in Day mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _listeningRoomDayTheme(),
          home: Scaffold(body: RepaintBoundary(child: _goldenShowcase())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/motion_widgets_day.png'),
    );
  }, tags: ['golden']);

  testWidgets('Golden: key Vox Motion widgets in Night mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 280));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _listeningRoomNightTheme(),
          home: Scaffold(body: RepaintBoundary(child: _goldenShowcase())),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/motion_widgets_night.png'),
    );
  }, tags: ['golden']);

  testWidgets('BeatClockScope drives BeatClock and stops in Gentle mode', (
    tester,
  ) async {
    var latest = BeatFrame.zero;

    await tester.pumpWidget(
      ProviderScope(
        child: BeatClockScope(
          child: MaterialApp(
            theme: _listeningRoomDayTheme(),
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  final clock = BeatClockScope.maybeOf(context)!;
                  return Column(
                    children: [
                      ValueListenableBuilder<BeatFrame>(
                        valueListenable: clock,
                        builder: (context, frame, _) {
                          latest = frame;
                          return Text('beat:${frame.beatCount}');
                        },
                      ),
                      ElevatedButton(
                        onPressed: () {
                          ref
                              .read(beatSourceProvider.notifier)
                              .setTrack(bpm: 124, playing: true, seed: 7);
                          ref
                              .read(beatSourceProvider.notifier)
                              .setScrubbing(true);
                        },
                        child: const Text('Play'),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          ref
                              .read(motionLevelProvider.notifier)
                              .setUserCalm(CalmLevel.gentle);
                        },
                        child: const Text('Gentle'),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    expect(latest, BeatFrame.zero);
    await tester.tap(find.text('Play'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(latest.beat, greaterThan(0));

    await tester.tap(find.text('Gentle'));
    await tester.pump();
    expect(latest, BeatFrame.zero);
  });

  testWidgets('RingBurst and EchoTicks animate sending to read lifecycle', (
    tester,
  ) async {
    var status = EchoTickState.sending;
    var trigger = 0;

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: _listeningRoomDayTheme(),
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: RingBurst(
                        trigger: trigger,
                        color: const Color(0xFFE8552B),
                      ),
                    ),
                    EchoTicks(
                      state: status,
                      idleColor: const Color(0xFF5A6472),
                      readColor: const Color(0xFF1E9E9A),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        setState(() {
                          status = status == EchoTickState.sending
                              ? EchoTickState.sent
                              : status == EchoTickState.sent
                              ? EchoTickState.delivered
                              : EchoTickState.read;
                          trigger++;
                        });
                      },
                      child: const Text('Advance'),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Advance'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Advance'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('Advance'));
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.bySemanticsLabel('Message read'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'PresenceOrb handles surge pulses, speaking outline, and glyphs',
    (tester) async {
      var pulse = 0;

      await tester.pumpWidget(
        ProviderScope(
          child: BeatClockScope(
            child: MaterialApp(
              theme: _listeningRoomDayTheme(),
              home: StatefulBuilder(
                builder: (context, setState) {
                  return Scaffold(
                    body: Wrap(
                      children: [
                        for (final glyph in PresenceGlyph.values)
                          PresenceOrb(
                            name: 'Maya ${glyph.name}',
                            crewColor: const Color(0xFF1E9E9A),
                            labelColor: Colors.white,
                            glyph: glyph,
                            pulse: pulse,
                            speaking: glyph == PresenceGlyph.ring,
                            badge: glyph == PresenceGlyph.ring
                                ? const Text('AUX')
                                : null,
                          ),
                        ElevatedButton(
                          onPressed: () => setState(() => pulse++),
                          child: const Text('Pulse'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pulse'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('AUX'), findsOneWidget);
    },
  );
}
