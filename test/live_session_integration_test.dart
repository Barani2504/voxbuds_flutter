import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/player/domain/music_source.dart';
import 'package:voxbuds/features/sessions/data/in_memory_session_bus.dart';
import 'package:voxbuds/features/sessions/domain/session_models.dart';
import 'package:voxbuds/features/sessions/domain/session_sync_engine.dart';
import 'package:voxbuds/features/sessions/presentation/controllers/sessions_controller.dart';
import 'package:voxbuds/features/sessions/presentation/sessions_screen.dart';
import 'package:voxbuds/features/sessions/presentation/vox_room_screen.dart';

import 'helpers/test_fixtures.dart';

void main() {
  group('3-Client Live Session Engine Integration', () {
    test('simulates 3 clients across late join, packet delay, <=250ms speed nudge, and host drop migration', () async {
      var fakeServerClockMs = 1764590400000;
      final bus = InMemorySessionBus(clockNowMs: () => fakeServerClockMs);
      const engine = SessionSyncEngine();

      // Client 1: Host with 0ms skew.
      final clientHost = bus.attachClient();
      // Client 2: Early listener with +320ms local clock skew & 35ms packet delay.
      final clientTwo = bus.attachClient(
        clientClockSkewMs: 320,
        packetDelayMs: 35,
      );
      // Client 3: Late joiner with -500ms skew & 80ms packet delay.
      final clientThree = bus.attachClient(
        clientClockSkewMs: -500,
        packetDelayMs: 80,
      );

      final created = await clientHost.createSession(
        title: '3-Client Test Room',
        mode: SessionMode.syncRoom,
        hostUid: 'u_host',
        hostName: 'Ari Vance',
        initialSongId: 's18',
        sourceId: 'voxbuds_catalog_v1',
      );

      fakeServerClockMs += 500;
      await clientTwo.joinSession(
        sessionId: created.id,
        uid: 'u_two',
        name: 'Maya Chen',
        sourceId: 'voxbuds_catalog_v1',
      );

      // Advance authoritative playback 12,000 ms before Client 3 joins late.
      fakeServerClockMs += 12000;
      final roomBeforeLateJoin = bus.roomById(created.id)!;

      final lateSnapshot = (await clientThree.joinSession(
        sessionId: created.id,
        uid: 'u_three',
        name: 'Leo Okafor',
        sourceId: 'voxbuds_catalog_v1',
      ))!;

      // 1. Late joiner computes positionMs + (serverNow - updatedAtServer) -> >250ms triggers hardSeek.
      const idleLocal = MusicPlaybackSnapshot(
        trackId: 's18',
        position: Duration.zero,
        duration: Duration(seconds: 210),
        playing: true,
        speed: 1,
      );
      final lateDecision = engine.evaluateSync(
        session: lateSnapshot,
        localPlayback: idleLocal,
        localSourceId: 'voxbuds_catalog_v1',
        serverNowMs: clientThree.serverNowMs(),
        trackDurationMs: 210000,
        trackAvailable: true,
      );
      expect(lateDecision.kind, SyncActionKind.hardSeek);
      expect(lateDecision.targetPositionMs, 12500);

      // 2. Client 2 drifts behind by 140 ms (<= 250 ms) -> speed nudge within +/- 2% (0.98..1.02).
      final slightlyBehindLocal = MusicPlaybackSnapshot(
        trackId: 's18',
        position: Duration(milliseconds: lateDecision.targetPositionMs - 140),
        duration: const Duration(seconds: 210),
        playing: true,
        speed: 1,
      );
      final nudgeDecision = engine.evaluateSync(
        session: roomBeforeLateJoin,
        localPlayback: slightlyBehindLocal,
        localSourceId: 'voxbuds_catalog_v1',
        serverNowMs: clientTwo.serverNowMs(),
        trackDurationMs: 210000,
        trackAvailable: true,
      );
      expect(nudgeDecision.kind, SyncActionKind.nudgeSpeed);
      expect(nudgeDecision.recommendedSpeed, greaterThan(1.0));
      expect(nudgeDecision.recommendedSpeed, lessThanOrEqualTo(1.02));

      // 3. Inside deadband (10 ms) -> nominal 1.0x speed.
      final alignedLocal = slightlyBehindLocal.copyWith(
        position: Duration(milliseconds: lateDecision.targetPositionMs - 10),
      );
      final inSyncDecision = engine.evaluateSync(
        session: roomBeforeLateJoin,
        localPlayback: alignedLocal,
        localSourceId: 'voxbuds_catalog_v1',
        serverNowMs: clientTwo.serverNowMs(),
        trackDurationMs: 210000,
        trackAvailable: true,
      );
      expect(inSyncDecision.kind, SyncActionKind.inSync);
      expect(inSyncDecision.recommendedSpeed, 1.0);

      // 4. Shared MusicSource mismatch pauses local playback safely.
      final mismatchDecision = engine.evaluateSync(
        session: roomBeforeLateJoin,
        localPlayback: alignedLocal,
        localSourceId: 'mismatched_source',
        serverNowMs: clientTwo.serverNowMs(),
        trackDurationMs: 210000,
        trackAvailable: true,
      );
      expect(mismatchDecision.kind, SyncActionKind.pauseSourceMismatch);

      // 5. Simulate abrupt RTDB host disconnect -> deterministic successor u_two claims host.
      await clientHost.triggerHostDisconnect(
        sessionId: created.id,
        hostUid: 'u_host',
      );
      final threeDenied = await clientThree.attemptHostMigration(
        sessionId: created.id,
        candidateUid: 'u_three',
      );
      expect(threeDenied, isFalse);

      final twoAccepted = await clientTwo.attemptHostMigration(
        sessionId: created.id,
        candidateUid: 'u_two',
      );
      expect(twoAccepted, isTrue);
      expect(bus.roomById(created.id)!.hostUid, 'u_two');

      // 6. Track unavailable fallback shifts to next queued track cleanly.
      await clientTwo.fallbackUnavailableTrack(
        sessionId: created.id,
        actorUid: 'u_two',
        fallbackPool: const ['s10', 's13', 's18'],
      );
      final afterFallback = bus.roomById(created.id)!;
      expect(afterFallback.state.trackId, 's10');
      expect(afterFallback.state.fallbackNote, isNotNull);
    });

    test('Pass the Aux turn timer derives strictly from server timestamps and rotates DJ', () async {
      var fakeServerClockMs = 1764590400000;
      final bus = InMemorySessionBus(clockNowMs: () => fakeServerClockMs);
      const engine = SessionSyncEngine();
      final host = bus.attachClient();
      final guest = bus.attachClient(clientClockSkewMs: 900);

      final auxRoom = await host.createSession(
        title: 'Aux Deck',
        mode: SessionMode.passTheAux,
        hostUid: 'u1',
        hostName: 'Ari Vance',
        initialSongId: 's1',
        sourceId: 'voxbuds_catalog_v1',
        turnDurationMs: 30000,
      );
      await guest.joinSession(
        sessionId: auxRoom.id,
        uid: 'u2',
        name: 'Maya Chen',
        sourceId: 'voxbuds_catalog_v1',
      );

      // Even with 900ms local skew, remainingTurnMs matches server clock.
      fakeServerClockMs += 20000;
      expect(
        engine.remainingTurnMs(
          session: bus.roomById(auxRoom.id)!,
          serverNowMs: guest.serverNowMs(),
        ),
        10000,
      );

      fakeServerClockMs += 11000;
      await host.rotateTurnIfExpired(
        sessionId: auxRoom.id,
        actorUid: 'u1',
        fallbackSongIds: const ['s1', 's10', 's13'],
      );
      expect(bus.roomById(auxRoom.id)!.state.djUid, 'u2');
    });
  });

  group('Sessions Hub & VoxRoom Widget Tests', () {
    testWidgets(
      'SessionsScreen shows Pass the Aux, Sync Room, and live rooms',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 960);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: voxTestOverrides(),
            child: MaterialApp(
              theme: VoxTheme.night(),
              home: const SessionsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pass the Aux'), findsWidgets);
        expect(find.text('Sync Room'), findsWidgets);

        await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
        await tester.pumpAndSettle();
        expect(find.text('Deep focus hour'), findsOneWidget);
        expect(find.text('Road trip auditions'), findsOneWidget);
      },
    );

    testWidgets(
      'VoxRoomScreen renders Pass the Aux stage and Sync Room queue',
      (tester) async {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(390, 960);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          ProviderScope(
            overrides: voxTestOverrides(),
            child: MaterialApp(
              theme: VoxTheme.night(),
              home: const VoxRoomScreen(sessionId: 'sl3'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Road trip auditions'), findsOneWidget);
        expect(find.text('AUX'), findsOneWidget);
        expect(find.text('Pass aux to next listener'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: voxTestOverrides(),
            child: MaterialApp(
              theme: VoxTheme.night(),
              home: const VoxRoomScreen(sessionId: 'sl2'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Deep focus hour'), findsOneWidget);
        expect(find.text('Voted queue'), findsOneWidget);

        final container = ProviderScope.containerOf(
          tester.element(find.byType(VoxRoomScreen)),
        );
        expect(
          container.read(sessionsControllerProvider).activeSession?.id,
          'sl2',
        );
      },
    );
  });
}
