import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:voxbuds/app.dart';
import 'package:voxbuds/core/theme/theme_controller.dart';
import 'package:voxbuds/core/theme/vox_theme.dart';
import 'package:voxbuds/features/chats/presentation/conversation_screen.dart';
import 'package:voxbuds/features/contacts/presentation/add_friend_screen.dart';
import 'package:voxbuds/features/contacts/presentation/contacts_screen.dart';
import 'package:voxbuds/features/library/presentation/playlist_screen.dart';
import 'package:voxbuds/features/onboarding/presentation/onboarding_screen.dart';
import 'package:voxbuds/features/player/presentation/lyrics_screen.dart';
import 'package:voxbuds/features/player/presentation/now_playing_screen.dart';
import 'package:voxbuds/features/player/presentation/queue_screen.dart';
import 'package:voxbuds/features/profile/presentation/profile_screen.dart';
import 'package:voxbuds/features/sessions/presentation/vox_room_screen.dart';
import 'package:voxbuds/features/settings/presentation/settings_screen.dart';
import 'package:voxbuds/features/system_states/presentation/system_states_screen.dart';

import 'helpers/test_fixtures.dart';

bool _fontsLoaded = false;

Future<void> _loadVoxTestFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;

  for (final entry in const [
    ('BricolageGrotesque', 'assets/fonts/BricolageGrotesque-Variable.ttf'),
    ('InstrumentSans', 'assets/fonts/InstrumentSans-Variable.ttf'),
  ]) {
    final file = File(entry.$2);
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    final loader = FontLoader(entry.$1)
      ..addFont(Future.syncValue(ByteData.view(bytes.buffer)));
    await loader.load();
  }

  final iconsFile = File(
    r'C:\dev\flutter\bin\cache\artifacts\material_fonts\MaterialIcons-Regular.otf',
  );
  if (iconsFile.existsSync()) {
    final bytes = await iconsFile.readAsBytes();
    final loader = FontLoader('MaterialIcons')
      ..addFont(Future.syncValue(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

Future<void> _writeBoundaryPng(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String outputPath,
) async {
  const pixelRatio = 2.0;
  final bytes = await tester.runAsync(() async {
    final renderObject =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  });

  final outFile = File(outputPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsBytesSync(bytes!);
}

Future<void> _setupMobileViewport(WidgetTester tester) async {
  const pixelRatio = 2.0;
  await tester.runAsync(_loadVoxTestFonts);
  tester.view.devicePixelRatio = pixelRatio;
  tester.view.physicalSize = const Size(390 * pixelRatio, 844 * pixelRatio);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _pumpAndCaptureStandalone(
  WidgetTester tester,
  GlobalKey boundaryKey,
  Widget child,
  String path,
) async {
  await tester.pumpWidget(
    RepaintBoundary(
      key: boundaryKey,
      child: ProviderScope(
        key: UniqueKey(),
        overrides: voxTestOverrides(),
        child: MaterialApp(theme: VoxTheme.night(), home: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await _writeBoundaryPng(tester, boundaryKey, path);
}

void main() {
  testWidgets(
    'captures 390x844 Flutter screenshots for all v1.0 screens in Dark & Light',
    (tester) async {
      await _setupMobileViewport(tester);
      final boundaryKey = GlobalKey();

      await tester.pumpWidget(
        RepaintBoundary(
          key: boundaryKey,
          child: ProviderScope(
            overrides: voxTestOverrides(),
            child: const VoxBudsApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/home_flutter.png',
      );

      // Explore tab + pushed Search screen
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/explore_flutter.png',
      );
      await tester.tap(find.text('Artists, songs, Buds, channels'));
      await tester.pumpAndSettle();
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/search_flutter.png',
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      // Sessions tab
      await tester.tap(find.text('Sessions'));
      await tester.pumpAndSettle();
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/sessions_flutter.png',
      );

      // Library tab
      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/library_flutter.png',
      );

      // Back to Home -> NowPlaying -> Lyrics
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pick up where you left off'));
      await tester.pumpAndSettle();
      expect(find.byType(NowPlayingScreen), findsOneWidget);
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/now_playing_flutter.png',
      );

      await tester.tap(find.byTooltip('Lyrics'));
      await tester.pumpAndSettle();
      expect(find.byType(LyricsScreen), findsOneWidget);
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/lyrics_flutter.png',
      );

      // Close Lyrics & NowPlaying, capture Chats & Conversation
      await tester.tap(find.byTooltip('Back to player'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close player'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chats'));
      await tester.pumpAndSettle();
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/chats_flutter.png',
      );

      await tester.tap(find.text('Maya Chen'));
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsOneWidget);
      await _writeBoundaryPng(
        tester,
        boundaryKey,
        'docs/parity/conversation_flutter.png',
      );

      // Standalone pushed v1.0 screens
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const VoxRoomScreen(sessionId: 'sl3'),
        'docs/parity/vox_room_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const PlaylistScreen(playlistId: 'p1'),
        'docs/parity/playlist_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const QueueScreen(),
        'docs/parity/queue_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const OnboardingScreen(),
        'docs/parity/onboarding_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const ContactsScreen(),
        'docs/parity/contacts_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const AddFriendScreen(),
        'docs/parity/add_friend_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const ProfileScreen(),
        'docs/parity/profile_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const SettingsScreen(),
        'docs/parity/settings_flutter.png',
      );
      await _pumpAndCaptureStandalone(
        tester,
        boundaryKey,
        const SystemStatesScreen(),
        'docs/parity/system_states_flutter.png',
      );
    },
    tags: ['parity'],
  );

  testWidgets('captures Lavender Mist (Light) Home 390x844 screenshot', (
    tester,
  ) async {
    await _setupMobileViewport(tester);
    final boundaryKey = GlobalKey();
    final container = ProviderContainer(overrides: voxTestOverrides());
    addTearDown(container.dispose);
    container.read(themeModeControllerProvider.notifier).themeMode =
        ThemeMode.light;

    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: UncontrolledProviderScope(
          container: container,
          child: const VoxBudsApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _writeBoundaryPng(
      tester,
      boundaryKey,
      'docs/parity/home_light_flutter.png',
    );
  }, tags: ['parity']);
}
