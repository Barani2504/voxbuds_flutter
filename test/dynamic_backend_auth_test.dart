import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/core/auth/vox_password_strength.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/library/presentation/controllers/library_controller.dart';
import 'package:voxbuds/features/onboarding/presentation/onboarding_screen.dart';
import 'package:voxbuds/features/player/data/just_audio_music_source.dart';
import 'package:voxbuds/features/player/data/mock_catalog_repository.dart';
import 'package:voxbuds/features/player/presentation/controllers/player_controller.dart';
import 'package:voxbuds/features/sessions/presentation/controllers/sessions_controller.dart';
import 'package:voxbuds/features/social/presentation/controllers/social_controller.dart';

void main() {
  group('Zero-Static Dynamic Architecture', () {
    test('Production controllers start unauthenticated and empty without static mocks', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final profile = container.read(userProfileControllerProvider);
      expect(profile.authenticated, isFalse);
      expect(profile.onboardingComplete, isFalse);
      expect(profile.displayName, isEmpty);
      expect(profile.id, isEmpty);

      final chats = container.read(chatsControllerProvider);
      expect(chats.threads, isEmpty);
      expect(chats.messagesByChat, isEmpty);
      expect(chats.incomingRequests, isEmpty);
      expect(chats.sentRequests, isEmpty);
      expect(chats.suggestedFriends, isEmpty);
      expect(chats.blockedUsers, isEmpty);

      final catalog = container.read(catalogRepositoryProvider);
      expect(catalog.songs, isEmpty);
      expect(catalog.artists, isEmpty);
      expect(catalog.albums, isEmpty);
      expect(catalog.playlists, isEmpty);
      expect(catalog.friends, isEmpty);
      expect(catalog.lyricsForSong('any'), isEmpty);

      final player = container.read(playerControllerProvider);
      expect(player.currentSong, isNull);
      expect(player.hasSong, isFalse);
      expect(player.userQueue, isEmpty);
      expect(player.contextQueue, isEmpty);
      expect(player.likedIds, isEmpty);

      final library = container.read(libraryControllerProvider);
      expect(library.playlists, isEmpty);

      final sessions = container.read(sessionsControllerProvider);
      expect(sessions.rooms, isEmpty);
    });

    test('signIn rejects unknown accounts when backend is unconfigured or user absent', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final ok = await container
          .read(userProfileControllerProvider.notifier)
          .signIn(email: 'ghost@voxbuds.app', password: 'Password!123');
      expect(ok, isFalse);

      final state = container.read(userProfileControllerProvider);
      expect(state.authenticated, isFalse);
      expect(state.authError, isNotNull);
    });

    test(
      'VoxPasswordStrength enforces length and character diversity criteria',
      () {
        final empty = VoxPasswordStrength.evaluate('');
        expect(empty.score, 0);
        expect(empty.isAcceptable, isFalse);

        final weak = VoxPasswordStrength.evaluate('abc');
        expect(weak.score, 1);
        expect(weak.label, 'Weak');
        expect(weak.isAcceptable, isFalse);

        final fair = VoxPasswordStrength.evaluate('Abc123');
        expect(fair.hasMinLength, isFalse);
        expect(fair.isAcceptable, isFalse);

        final strong = VoxPasswordStrength.evaluate('VoxBuds2026!');
        expect(strong.score, 5);
        expect(strong.label, 'Fortified');
        expect(strong.isAcceptable, isTrue);
        expect(strong.fraction, 1.0);
      },
    );

    testWidgets(
      'Unauthenticated VoxBudsApp redirects cleanly to OnboardingScreen',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 892));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(const ProviderScope(child: VoxBudsApp()));
        await tester.pumpAndSettle();

        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(find.text('Skip'), findsOneWidget);
      },
    );

    testWidgets(
      'OnboardingScreen Sign In / Create Account shows animated Password Strength meter',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(412, 892));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: VoxTheme.night(),
              home: const OnboardingScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Skip'));
        await tester.pumpAndSettle();

        expect(find.text('Welcome back'), findsOneWidget);
        await tester.tap(find.text('Create account'));
        await tester.pumpAndSettle();

        expect(find.text('Create your account'), findsOneWidget);
        expect(find.text('Enter password'), findsOneWidget);
        expect(find.text('8+ chars'), findsOneWidget);

        await tester.enterText(
          find.widgetWithText(TextField, 'Password'),
          'VoxBuds2026!',
        );
        await tester.pumpAndSettle();

        expect(find.text('Fortified'), findsOneWidget);
      },
    );

    test('YoutubeMusicSource instantiates cleanly in headless tests without platform audio', () {
      final source = YoutubeMusicSource(
        catalog: const YoutubeCatalogRepository(),
        enablePlatformAudio: false,
      );
      expect(source.iframeController, isNull);
      unawaited(source.dispose());
    });
  });
}
